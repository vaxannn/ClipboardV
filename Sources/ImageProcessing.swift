import AppKit
import CryptoKit
import ImageIO
import UniformTypeIdentifiers

/// Նկարների մշակում՝ աշխատում է ֆոնային հերթում, հիմնական thread-ը չի բեռնում
enum ImageProcessing {
    /// Սրանից մեծ նկարները չենք պահում
    static let maxBytes = 10 * 1024 * 1024
    static let thumbnailPixels = 160

    struct Prepared {
        let data: Data
        let ext: String
        let width: Int
        let height: Int
        let hash: String
    }

    /// PNG-ն ու JPEG-ը պահում ենք ինչպես կան, մնացածը (TIFF, HEIC…) դարձնում ենք PNG
    static func prepare(_ raw: Data) -> Prepared? {
        guard let src = CGImageSourceCreateWithData(raw as CFData, nil),
              let type = CGImageSourceGetType(src) as String?,
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let rawW = props[kCGImagePropertyPixelWidth] as? Int,
              let rawH = props[kCGImagePropertyPixelHeight] as? Int else { return nil }
        let (w, h) = orient(rawW, rawH, props)

        var data = raw
        var ext = "png"
        if type == UTType.jpeg.identifier {
            ext = "jpg"
        } else if type != UTType.png.identifier {
            guard let cg = CGImageSourceCreateImageAtIndex(src, 0, nil),
                  let png = encodePNG(cg) else { return nil }
            data = png
        }
        guard data.count <= maxBytes else { return nil }
        let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        return Prepared(data: data, ext: ext, width: w, height: h, hash: hash)
    }

    static func thumbnail(of url: URL) -> Data? {
        downsampled(url, maxPixels: thumbnailPixels).flatMap(encodePNG)
    }

    /// ImageIO-ն կարդում է միայն այնքան, որքան պետք է փոքր տարբերակի համար՝ ամբողջ նկարը հիշողություն չի բեռնում
    static func downsampled(_ url: URL, maxPixels: Int) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }

    /// Ցուցադրվող չափը (EXIF պտույտը հաշվի առած)՝ առանց նկարը բացելու
    static func displaySize(of url: URL) -> (width: Int, height: Int)? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Int,
              let h = props[kCGImagePropertyPixelHeight] as? Int else { return nil }
        return orient(w, h, props)
    }

    /// iPhone-ի լուսանկարները պահվում են հորիզոնական + «պտտել 90°» նշումով (EXIF 5…8)
    private static func orient(_ w: Int, _ h: Int, _ props: [CFString: Any]) -> (Int, Int) {
        let o = props[kCGImagePropertyOrientation] as? Int ?? 1
        return (5...8).contains(o) ? (h, w) : (w, h)
    }

    static func isImageFile(_ url: URL) -> Bool {
        UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) ?? false
    }

    private static func encodePNG(_ image: CGImage) -> Data? {
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, nil)
        return CGImageDestinationFinalize(dest) ? out as Data : nil
    }
}

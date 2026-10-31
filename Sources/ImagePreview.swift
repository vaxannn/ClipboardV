import AppKit

/// Նկարի նախադիտում մենյուի կողքին, երբ մկնիկը նկարի տողի վրա է (ինչպես տեքստի tooltip-ը)։
///
/// Չափը.
/// - նկարը ցույց է տրվում իր բնական չափով (պիքսելներ ÷ էկրանի scale), այսինքն երբեք չի ձգվում ու չի մշուշվում
/// - եթե բնական չափը չի տեղավորվում, փոքրացվում է՝ զբաղեցնելով մենյուից մինչև էկրանի եզրն ամբողջ ազատ տեղը
/// - նախադիտումը պատրաստվում է ճիշտ ցուցադրվող չափով, ոչ ավելի
@MainActor
final class ImagePreview {
    /// Բացվածք էկրանի եզրից և մենյուից (կետերով)
    private static let margin: CGFloat = 20
    private static let padding: CGFloat = 6

    private let panel: NSPanel
    private let imageView = NSImageView()
    private let cache = NSCache<NSString, NSImage>()
    private var currentKey: String?
    /// Ցուցադրվող չափերը՝ ֆայլից մեկ անգամ կարդացած
    private var sizes: [String: (width: Int, height: Int)] = [:]

    init() {
        cache.totalCostLimit = 64 * 1024 * 1024
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none

        let background = NSVisualEffectView()
        background.material = .menu
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 10
        background.layer?.masksToBounds = true
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.wantsLayer = true
        imageView.layer?.cornerRadius = 6
        imageView.layer?.masksToBounds = true
        background.addSubview(imageView)
        panel.contentView = background
    }

    /// `row`՝ մենյուի տողի շրջանակը էկրանի կոորդինատներով (մենյուի տեսանելի եզրը և տողի բարձրությունը)
    func show(_ info: ImageInfo, url: URL, row: NSRect) {
        currentKey = info.file
        if let size = sizes[info.file] {
            show(info, size: size, url: url, row: row)
            return
        }
        // Պահված չափերը կարող են պտույտը հաշվի առած չլինել (հին տարրեր)՝ ճշտում ենք ֆայլից
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let size = ImageProcessing.displaySize(of: url) ?? (info.width, info.height)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.sizes[info.file] = size
                    if self.currentKey == info.file { self.show(info, size: size, url: url, row: row) }
                }
            }
        }
    }

    private func show(_ info: ImageInfo, size: (width: Int, height: Int), url: URL, row: NSRect) {
        guard let screen = NSScreen.screens.first(where: { $0.frame.intersects(row) }) ?? NSScreen.main else { return }
        let layout = Self.layout(width: size.width, height: size.height, row: row, screen: screen)
        let scale = screen.backingScaleFactor
        let maxPixels = Int((max(layout.image.width, layout.image.height) * scale).rounded())
        let key = "\(info.file)@\(maxPixels)"
        currentKey = key

        if let cached = cache.object(forKey: key as NSString) {
            present(cached, layout: layout)
            return
        }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let cg = ImageProcessing.downsampled(url, maxPixels: maxPixels) else { return }
            let image = NSImage(cgImage: cg, size: NSSize(width: CGFloat(cg.width) / scale, height: CGFloat(cg.height) / scale))
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.cache.setObject(image, forKey: key as NSString, cost: cg.width * cg.height * 4)
                    if self.currentKey == key { self.present(image, layout: layout) }
                }
            }
        }
    }

    func hide() {
        currentKey = nil
        panel.orderOut(nil)
    }

    /// Մենյուն փակելիս հիշողությունն ազատում ենք
    func reset() {
        hide()
        cache.removeAllObjects()
        sizes.removeAll()
    }

    // MARK: - Դասավորություն

    private struct Layout {
        let panel: NSRect
        let image: NSSize
    }

    private static func layout(width: Int, height: Int, row: NSRect, screen: NSScreen) -> Layout {
        let visible = screen.visibleFrame
        // Տողերը մենյուի եզրից մի քանի կետ ներս են
        let menuLeft = row.minX - 5
        let menuRight = row.maxX + 5

        // Ազատ տարածք ձախից և աջից. ընտրում ենք ավելի մեծը (սովորաբար ձախը)
        let left = (min: visible.minX + margin, max: menuLeft - margin)
        let right = (min: menuRight + margin, max: visible.maxX - margin)
        let onLeft = left.max - left.min >= right.max - right.min
        let area = onLeft ? left : right
        let available = NSSize(width: max(area.max - area.min, 120) - padding * 2,
                               height: visible.height - margin * 2 - padding * 2)

        // Բնական չափը կետերով, ապա փոքրացնում ենք, եթե չի տեղավորվում (երբեք չենք մեծացնում)
        let scale = screen.backingScaleFactor
        let natural = NSSize(width: CGFloat(width) / scale, height: CGFloat(height) / scale)
        let fit = min(available.width / natural.width, available.height / natural.height, 1)
        let image = NSSize(width: (natural.width * fit).rounded(), height: (natural.height * fit).rounded())
        let size = NSSize(width: image.width + padding * 2, height: image.height + padding * 2)

        // Մեծ (փոքրացված) նկարը՝ ազատ տարածքի մեջտեղում, որ եզրից ու մենյուից հավասար հեռու լինի։
        // Իրական չափով նկարը՝ մենյուի կողքին։
        let x: CGFloat
        if fit < 1 {
            x = area.min + (area.max - area.min - size.width) / 2
        } else {
            x = onLeft ? area.max - size.width : area.min
        }
        // Ուղղահայաց՝ տողի մակարդակին, բայց էկրանի սահմաններում
        var y = row.midY - size.height / 2
        y = min(max(y, visible.minY + margin), visible.maxY - margin - size.height)

        return Layout(panel: NSRect(x: x.rounded(), y: y.rounded(), width: size.width, height: size.height), image: image)
    }

    private func present(_ image: NSImage, layout: Layout) {
        imageView.image = image
        imageView.frame = NSRect(x: Self.padding, y: Self.padding, width: layout.image.width, height: layout.image.height)
        panel.setFrame(layout.panel, display: true)
        panel.orderFront(nil)
    }
}

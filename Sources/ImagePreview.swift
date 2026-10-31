import AppKit

/// Նկարի նախադիտում մենյուի կողքին, երբ մկնիկը նկարի տողի վրա է (ինչպես տեքստի tooltip-ը)
@MainActor
final class ImagePreview {
    /// Նախադիտման առավելագույն չափը (կետերով), Retina-ի համար պատրաստվում է 2x
    static let maxSize = NSSize(width: 320, height: 240)

    private let panel: NSPanel
    private let imageView = NSImageView()
    private let cache = NSCache<NSString, NSImage>()
    private var currentFile: String?
    private static let padding: CGFloat = 6

    init() {
        cache.countLimit = 8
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

    func show(_ info: ImageInfo, url: URL) {
        currentFile = info.file
        if let cached = cache.object(forKey: info.file as NSString) {
            present(cached)
            return
        }
        let maxPixels = Int(max(Self.maxSize.width, Self.maxSize.height) * 2)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let cg = ImageProcessing.downsampled(url, maxPixels: maxPixels) else { return }
            let image = NSImage(cgImage: cg, size: NSSize(width: cg.width / 2, height: cg.height / 2))
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.cache.setObject(image, forKey: info.file as NSString)
                    if self.currentFile == info.file { self.present(image) }
                }
            }
        }
    }

    func hide() {
        currentFile = nil
        panel.orderOut(nil)
    }

    /// Մենյուն փակելիս հիշողությունն ազատում ենք
    func reset() {
        hide()
        cache.removeAllObjects()
    }

    private func present(_ image: NSImage) {
        let scale = min(Self.maxSize.width / image.size.width, Self.maxSize.height / image.size.height, 1)
        let fitted = NSSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let size = NSSize(width: fitted.width + Self.padding * 2, height: fitted.height + Self.padding * 2)

        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? .zero
        let menu = Self.menuWindowFrame() ?? NSRect(x: mouse.x, y: mouse.y, width: 0, height: 0)

        // Ձախից, իսկ եթե տեղ չկա՝ աջից
        var x = menu.minX - size.width - 4
        if x < visible.minX { x = menu.maxX + 4 }
        var y = mouse.y - size.height / 2
        y = min(max(y, visible.minY + 4), visible.maxY - size.height - 4)

        imageView.image = image
        imageView.frame = NSRect(x: Self.padding, y: Self.padding, width: fitted.width, height: fitted.height)
        panel.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
        panel.orderFront(nil)
    }

    /// Բաց մենյուի պատուհանի շրջանակը (մեր պրոցեսի popup-menu մակարդակի պատուհանը)
    private static func menuWindowFrame() -> NSRect? {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else { return nil }
        let pid = Int(ProcessInfo.processInfo.processIdentifier)
        let level = Int(CGWindowLevelForKey(.popUpMenuWindow))
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let frames: [NSRect] = list.compactMap { w in
            guard w[kCGWindowOwnerPID as String] as? Int == pid,
                  w[kCGWindowLayer as String] as? Int == level,
                  let b = w[kCGWindowBounds as String] as? [String: CGFloat],
                  let x = b["X"], let y = b["Y"], let width = b["Width"], let height = b["Height"],
                  height > 40 else { return nil }
            return NSRect(x: x, y: primaryHeight - y - height, width: width, height: height)
        }
        return frames.max { $0.height < $1.height }
    }
}

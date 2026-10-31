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
    private static let margin: CGFloat = 28
    private static let gap: CGFloat = 28
    private static let padding: CGFloat = 6

    private let panel: NSPanel
    private let imageView = NSImageView()
    private let cache = NSCache<NSString, NSImage>()
    private var currentKey: String?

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

    func show(_ info: ImageInfo, url: URL) {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        let layout = Self.layout(for: info, mouse: mouse, screen: screen)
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
    }

    // MARK: - Դասավորություն

    private struct Layout {
        let panel: NSRect
        let image: NSSize
    }

    private static func layout(for info: ImageInfo, mouse: NSPoint, screen: NSScreen) -> Layout {
        let visible = screen.visibleFrame
        let menu = menuWindowFrame() ?? NSRect(x: mouse.x, y: mouse.y, width: 0, height: 0)

        // Ազատ տեղ ձախից և աջից. ընտրում ենք ավելի մեծը (սովորաբար ձախը)
        let leftWidth = menu.minX - gap - (visible.minX + margin)
        let rightWidth = visible.maxX - margin - (menu.maxX + gap)
        let onLeft = leftWidth >= rightWidth
        let available = NSSize(width: max(onLeft ? leftWidth : rightWidth, 120) - padding * 2,
                               height: visible.height - margin * 2 - padding * 2)

        // Բնական չափը կետերով, ապա փոքրացնում ենք, եթե չի տեղավորվում (երբեք չենք մեծացնում)
        let scale = screen.backingScaleFactor
        let natural = NSSize(width: CGFloat(info.width) / scale, height: CGFloat(info.height) / scale)
        let fit = min(available.width / natural.width, available.height / natural.height, 1)
        let image = NSSize(width: (natural.width * fit).rounded(), height: (natural.height * fit).rounded())
        let size = NSSize(width: image.width + padding * 2, height: image.height + padding * 2)

        // Հորիզոնական՝ մենյուի կողքին։ Մեծ նկարը հասնում է եզրին, ու բացվածքները երկու կողմից հավասար են
        let x = onLeft ? menu.minX - gap - size.width : menu.maxX + gap
        // Ուղղահայաց՝ մկնիկի մակարդակին, բայց էկրանի սահմաններում
        var y = mouse.y - size.height / 2
        y = min(max(y, visible.minY + margin), visible.maxY - margin - size.height)

        return Layout(panel: NSRect(x: x.rounded(), y: y.rounded(), width: size.width, height: size.height), image: image)
    }

    private func present(_ image: NSImage, layout: Layout) {
        imageView.image = image
        imageView.frame = NSRect(x: Self.padding, y: Self.padding, width: layout.image.width, height: layout.image.height)
        panel.setFrame(layout.panel, display: true)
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

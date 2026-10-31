import AppKit

/// Նկարի տող մենյուում՝ փոքրիկ պատկեր + անուն։
/// macOS-ի նոր տարբերակները NSMenuItem.image-ը միշտ չէ, որ ցույց են տալիս, դրա համար տողը նկարում ենք ինքներս։
final class ImageMenuItemView: NSView {
    private let icon: NSImage?
    private let title: String
    private let key: String

    static let height: CGFloat = 26
    private static let iconSide: CGFloat = 18
    private static let inset: CGFloat = 14

    init(icon: NSImage?, title: String, key: String) {
        self.icon = icon
        self.title = title
        self.key = key
        super.init(frame: NSRect(x: 0, y: 0, width: 260, height: Self.height))
        autoresizingMask = [.width]
        setAccessibilityRole(.menuItem)
        setAccessibilityLabel(title)
    }

    required init?(coder: NSCoder) { fatalError() }

    private var highlighted: Bool { enclosingMenuItem?.isHighlighted ?? false }

    override func draw(_ dirtyRect: NSRect) {
        if highlighted {
            NSColor.selectedContentBackgroundColor.setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 1), xRadius: 6, yRadius: 6).fill()
        }

        let iconRect = NSRect(x: Self.inset, y: (bounds.height - Self.iconSide) / 2, width: Self.iconSide, height: Self.iconSide)
        if let icon {
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(roundedRect: iconRect, xRadius: 3, yRadius: 3).addClip()
            // Կենտրոնից կտրված (aspect fill)
            let s = icon.size
            let scale = max(iconRect.width / s.width, iconRect.height / s.height)
            let drawn = NSSize(width: s.width * scale, height: s.height * scale)
            icon.draw(in: NSRect(x: iconRect.midX - drawn.width / 2, y: iconRect.midY - drawn.height / 2,
                                 width: drawn.width, height: drawn.height))
            NSGraphicsContext.restoreGraphicsState()
        } else if let symbol = NSImage(systemSymbolName: "photo", accessibilityDescription: nil) {
            symbol.draw(in: iconRect)
        }

        let font = NSFont.menuFont(ofSize: 0)
        let textColor: NSColor = highlighted ? .selectedMenuItemTextColor : .labelColor
        let keyColor: NSColor = highlighted ? .selectedMenuItemTextColor : .tertiaryLabelColor

        let keyAttrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: keyColor]
        let keySize = (key as NSString).size(withAttributes: keyAttrs)
        let keyX = bounds.width - Self.inset - 6 - keySize.width
        if !key.isEmpty {
            (key as NSString).draw(at: NSPoint(x: keyX, y: (bounds.height - keySize.height) / 2), withAttributes: keyAttrs)
        }

        let para = NSMutableParagraphStyle()
        para.lineBreakMode = .byTruncatingTail
        let textAttrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: textColor, .paragraphStyle: para]
        let textX = iconRect.maxX + 7
        let textHeight = (title as NSString).size(withAttributes: textAttrs).height
        (title as NSString).draw(in: NSRect(x: textX, y: (bounds.height - textHeight) / 2,
                                            width: keyX - textX - 12, height: textHeight), withAttributes: textAttrs)
    }

    /// Մենյուի լայնությունը որոշվում է ամենալայն տողով, դրա համար ասում ենք մեր ցանկալի լայնությունը
    override var intrinsicContentSize: NSSize {
        let w = (title as NSString).size(withAttributes: [.font: NSFont.menuFont(ofSize: 0)]).width
        return NSSize(width: Self.inset + Self.iconSide + 7 + w + 12 + 40, height: Self.height)
    }

    override func mouseUp(with event: NSEvent) {
        guard let item = enclosingMenuItem, let menu = item.menu else { return }
        let index = menu.index(of: item)
        menu.cancelTracking()
        menu.performActionForItem(at: index)
    }
}

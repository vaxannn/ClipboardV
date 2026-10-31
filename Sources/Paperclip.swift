import AppKit

/// Դասական սկրեպ՝ մեկ անընդհատ մետաղալար, 18×18 կետանոց դաշտում, ուղղահայաց։
/// Օգտագործվում է և՛ մենյու բարում, և՛ հավելվածի պատկերակում։
func paperclipPath() -> NSBezierPath {
    let p = NSBezierPath()
    p.move(to: NSPoint(x: 12.3, y: 10.6))                       // պոչի ծայրը
    p.line(to: NSPoint(x: 12.3, y: 4.3))
    p.appendArc(withCenter: NSPoint(x: 9.0, y: 4.3), radius: 3.3, startAngle: 0, endAngle: 180, clockwise: true)
    p.line(to: NSPoint(x: 5.7, y: 13.6))                        // ձախ արտաքին ոտք
    p.appendArc(withCenter: NSPoint(x: 7.9, y: 13.6), radius: 2.2, startAngle: 180, endAngle: 0, clockwise: true)
    p.line(to: NSPoint(x: 10.1, y: 5.6))                        // աջ ոտք
    p.appendArc(withCenter: NSPoint(x: 8.85, y: 5.6), radius: 1.25, startAngle: 0, endAngle: 180, clockwise: true)
    p.line(to: NSPoint(x: 7.6, y: 11.6))                        // ներքին ոտքի ծայրը
    p.lineCapStyle = .round
    p.lineJoinStyle = .round
    return p
}

func menuBarIcon() -> NSImage {
    let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
        let p = paperclipPath()
        // Մի քիչ լայն՝ բարձրությունը նույնն է
        var widen = AffineTransform(translationByX: 9, byY: 0)
        widen.scale(x: 1.05, y: 1)
        widen.translate(x: -9, y: 0)
        p.transform(using: widen)
        p.lineWidth = 1.15
        NSColor.black.setStroke()
        p.stroke()
        return true
    }
    img.isTemplate = true
    return img
}

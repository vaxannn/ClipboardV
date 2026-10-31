// xcrun swiftc Sources/Paperclip.swift tools/icon/main.swift -o /tmp/cvicon && /tmp/cvicon
// iconutil -c icns AppIcon.iconset -o AppIcon.icns && rm -rf AppIcon.iconset
import AppKit

func c(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)

    // Մուգ ֆոն
    let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
    let bg = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)
    ctx.saveGState()
    let sh = NSShadow(); sh.shadowColor = c(0, 0.5); sh.shadowBlurRadius = 30; sh.shadowOffset = NSSize(width: 0, height: -12); sh.set()
    c(0x111113).setFill(); bg.fill()
    ctx.restoreGState()
    NSGradient(colors: [c(0x2E2E32), c(0x18181B), c(0x0B0B0D)])!.draw(in: bg, angle: -90)
    // Մեղմ լույս վերևից
    ctx.saveGState(); bg.addClip()
    NSGradient(colors: [c(0xFFFFFF, 0.10), c(0xFFFFFF, 0)])!
        .draw(fromCenter: NSPoint(x: 420, y: 820), radius: 0, toCenter: NSPoint(x: 420, y: 820), radius: 620, options: [])
    ctx.restoreGState()
    // Բարակ եզր, վերևում ավելի պայծառ
    let rim = NSBezierPath(roundedRect: tile.insetBy(dx: 2, dy: 2), xRadius: 183, yRadius: 183)
    ctx.saveGState()
    ctx.addPath(rim.cgPath); ctx.setLineWidth(4); ctx.replacePathWithStrokedPath(); ctx.clip()
    NSGradient(colors: [c(0xFFFFFF, 0.06), c(0xFFFFFF, 0.32)])!.draw(in: tile, angle: 90)
    ctx.restoreGState()

    // Սկրեպ՝ թեքված, քրոմե գրադիենտով
    let clip = paperclipPath()
    var t = AffineTransform()
    t.translate(x: 512, y: 500)
    t.rotate(byDegrees: -38)
    t.scale(38)
    t.translate(x: -9, y: -8.4)
    clip.transform(using: t)
    clip.lineWidth = 30

    // Ստվեր
    ctx.saveGState()
    let cs = NSShadow(); cs.shadowColor = c(0, 0.7); cs.shadowBlurRadius = 26; cs.shadowOffset = NSSize(width: 6, height: -16); cs.set()
    c(0x8A8A90).setStroke(); clip.stroke()
    ctx.restoreGState()

    // Քրոմ՝ գծի ներսում գրադիենտ
    ctx.saveGState()
    ctx.addPath(clip.cgPath)
    ctx.setLineWidth(30); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let b = clip.bounds.insetBy(dx: -20, dy: -20)
    NSGradient(colors: [c(0xFFFFFF), c(0xC9C9CE), c(0x8E8E95), c(0xF2F2F4), c(0xA4A4AB), c(0xE6E6EA)],
               atLocations: [0, 0.2, 0.42, 0.6, 0.8, 1], colorSpace: .sRGB)!
        .draw(in: NSBezierPath(rect: b), angle: -30)
    ctx.restoreGState()

    // Բարակ փայլ մետաղալարի վրա
    let hi = clip.copy() as! NSBezierPath
    hi.transform(using: AffineTransform(translationByX: -3, byY: 4))
    hi.lineWidth = 6
    c(0xFFFFFF, 0.55).setStroke(); hi.stroke()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let set = "AppIcon.iconset"
try? FileManager.default.removeItem(atPath: set)
try! FileManager.default.createDirectory(atPath: set, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try! render(base).write(to: URL(fileURLWithPath: "\(set)/icon_\(base)x\(base).png"))
    try! render(base * 2).write(to: URL(fileURLWithPath: "\(set)/icon_\(base)x\(base)@2x.png"))
}
try! render(1024).write(to: URL(fileURLWithPath: "icon_preview.png"))

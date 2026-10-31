// swift tools/make_icon.swift && iconutil -c icns AppIcon.iconset -o AppIcon.icns && rm -rf AppIcon.iconset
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

    let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
    let bg = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)
    ctx.saveGState()
    let sh = NSShadow(); sh.shadowColor = c(0, 0.3); sh.shadowBlurRadius = 28; sh.shadowOffset = NSSize(width: 0, height: -10); sh.set()
    c(0x3A6BF0).setFill(); bg.fill()
    ctx.restoreGState()
    NSGradient(colors: [c(0x6FA8FF), c(0x4C6EF5), c(0x7B4DE8)])!.draw(in: bg, angle: -60)
    NSGradient(colors: [c(0xFFFFFF, 0.25), c(0xFFFFFF, 0)])!.draw(in: bg, relativeCenterPosition: NSPoint(x: -0.5, y: 0.6))

    // Թղթի թերթ
    ctx.saveGState()
    ctx.translateBy(x: 512, y: 500); ctx.rotate(by: 0.08)
    let paper = NSBezierPath(roundedRect: NSRect(x: -210, y: -270, width: 420, height: 520), xRadius: 40, yRadius: 40)
    let ps = NSShadow(); ps.shadowColor = c(0x1A1F5C, 0.35); ps.shadowBlurRadius = 30; ps.shadowOffset = NSSize(width: 0, height: -14); ps.set()
    c(0xFFFFFF).setFill(); paper.fill()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.translateBy(x: 512, y: 500); ctx.rotate(by: 0.08)
    NSGradient(colors: [c(0xFFFFFF), c(0xEEF2FF)])!.draw(in: paper, angle: -90)
    for (i, w) in [300.0, 260, 300, 200].enumerated() {
        c(0xC9D3F5).setFill()
        NSBezierPath(roundedRect: NSRect(x: -150, y: 40 - Double(i) * 70, width: w, height: 26), xRadius: 13, yRadius: 13).fill()
    }
    ctx.restoreGState()

    // Սկրեպ
    let cfg = NSImage.SymbolConfiguration(pointSize: 340, weight: .semibold)
        .applying(.init(paletteColors: [c(0xAEB6D0)]))
    if let clip = NSImage(systemSymbolName: "paperclip", accessibilityDescription: nil)?.withSymbolConfiguration(cfg) {
        ctx.saveGState()
        ctx.translateBy(x: 400, y: 650); ctx.rotate(by: 0.62)
        let s = clip.size
        let cs = NSShadow(); cs.shadowColor = c(0x14183F, 0.45); cs.shadowBlurRadius = 18; cs.shadowOffset = NSSize(width: 6, height: -10); cs.set()
        clip.draw(in: NSRect(x: -s.width / 2, y: -s.height / 2, width: s.width, height: s.height))
        ctx.restoreGState()
    }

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

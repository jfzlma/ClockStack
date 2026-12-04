// Usage: swift make-icon.swift <output.iconset>
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px)
    let box = NSRect(x: s * 0.1, y: s * 0.1, width: s * 0.8, height: s * 0.8)
    let tile = NSBezierPath(roundedRect: box, xRadius: s * 0.18, yRadius: s * 0.18)
    NSGradient(starting: NSColor(red: 0.12, green: 0.20, blue: 0.38, alpha: 1),
               ending: NSColor(red: 0.07, green: 0.48, blue: 0.56, alpha: 1))!.draw(in: tile, angle: 90)
    let face = NSBezierPath(ovalIn: box.insetBy(dx: s * 0.14, dy: s * 0.14))
    NSColor.white.setFill(); face.fill()
    let c = NSPoint(x: s / 2, y: s / 2)
    func hand(_ dx: CGFloat, _ dy: CGFloat, _ color: NSColor) {
        let p = NSBezierPath(); p.move(to: c); p.line(to: NSPoint(x: c.x + s * dx, y: c.y + s * dy))
        p.lineWidth = s * 0.042; p.lineCapStyle = .round; color.setStroke(); p.stroke()
    }
    let ink = NSColor(red: 0.12, green: 0.20, blue: 0.38, alpha: 1)
    hand(0, 0.19, ink); hand(0.13, 0, ink); hand(-0.10, -0.10, NSColor(red: 0.95, green: 0.45, blue: 0.25, alpha: 1))
    return rep.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try draw(size).write(to: out.appendingPathComponent("icon_\(size)x\(size).png"))
    try draw(size * 2).write(to: out.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}

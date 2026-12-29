import AppKit

func draw(_ size: Int, _ name: String) throws {
    let pixels = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                                  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                  colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: pixels)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: CGFloat(size)/1024, y: CGFloat(size)/1024)
    let tile = NSBezierPath(roundedRect: NSRect(x: 98, y: 98, width: 828, height: 828),
                            xRadius: 195, yRadius: 195)
    ctx.saveGState()
    ctx.setShadow(offset: .init(width: 0, height: -13), blur: 24, color: NSColor.black.withAlphaComponent(0.24).cgColor)
    NSColor.black.setFill()
    tile.fill()
    ctx.restoreGState()
    NSGradient(colors: [NSColor(srgbRed: 0.02, green: 0.57, blue: 0.46, alpha: 1),
                        NSColor(srgbRed: 0, green: 0.22, blue: 0.24, alpha: 1)])!.draw(in: tile, angle: -65)
    for (i, h) in [142, 309, 494, 274, 155].enumerated() {
        let x = 232 + i * 122
        let bar = NSBezierPath(roundedRect: NSRect(x: x, y: 517-h/2, width: 72, height: h), xRadius: 36, yRadius: 36)
        (i == 2 ? NSColor(srgbRed: 0.77, green: 1, blue: 0.61, alpha: 1) : NSColor.white).setFill()
        bar.fill()
    }
    NSGraphicsContext.restoreGraphicsState()
    let png = pixels.representation(using: .png, properties: [:])!
    try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1] + "/" + name + ".png"))
}
for size in [16, 32, 128, 256, 512] {
    try draw(size, "icon_\(size)x\(size)")
    try draw(size * 2, "icon_\(size)x\(size)@2x")
}

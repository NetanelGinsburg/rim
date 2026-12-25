// Draws the app icon: a finger sliding along the rim of a trackpad. Usage: swift scripts/icon.swift <folder.iconset>
import AppKit

let folder = CommandLine.arguments[1]
try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)

func draw(_ pixels: Int) -> Data {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let transform = NSAffineTransform()
    transform.scale(by: Double(pixels) / 1024)
    transform.concat()

    let plate = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSColor(white: 0.965, alpha: 1).setFill()
    plate.fill()
    // A hairline keeps the light plate visible on a light background.
    NSColor(white: 0, alpha: 0.12).setStroke()
    plate.lineWidth = 4
    plate.stroke()

    // Small sizes need a heavier line to stay readable.
    let line = pixels <= 32 ? 76.0 : 60.0
    let pad = NSRect(x: 226, y: 316, width: 572, height: 380), corner = 84.0
    let rim = NSBezierPath(roundedRect: pad, xRadius: corner, yRadius: corner)
    rim.lineWidth = line
    NSColor(white: 0.13, alpha: 1).setStroke()
    rim.stroke()

    // The way the finger has come: up the right edge, around the corner.
    let blue = NSColor(srgbRed: 0.13, green: 0.44, blue: 0.98, alpha: 1)
    let finger = NSPoint(x: pad.minX + 300, y: pad.maxY)
    let slide = NSBezierPath()
    slide.move(to: NSPoint(x: pad.maxX, y: pad.minY + 120))
    slide.line(to: NSPoint(x: pad.maxX, y: pad.maxY - corner))
    slide.appendArc(
        withCenter: NSPoint(x: pad.maxX - corner, y: pad.maxY - corner), radius: corner, startAngle: 0, endAngle: 90)
    slide.line(to: finger)
    slide.lineWidth = line
    slide.lineCapStyle = .round
    blue.setStroke()
    slide.stroke()
    for (size, color) in [(pixels <= 32 ? 190.0 : 144.0, blue), (pixels <= 32 ? 84.0 : 66.0, NSColor.white)] {
        color.setFill()
        NSBezierPath(ovalIn: NSRect(x: finger.x - size / 2, y: finger.y - size / 2, width: size, height: size)).fill()
    }
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try draw(size).write(to: URL(filePath: "\(folder)/icon_\(size)x\(size).png"))
    try draw(size * 2).write(to: URL(filePath: "\(folder)/icon_\(size)x\(size)@2x.png"))
}

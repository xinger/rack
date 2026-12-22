import AppKit

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let factor = CGFloat(pixels) / 1024
        NSGraphicsContext.current!.cgContext.scaleBy(x: factor, y: factor)
        let square = NSBezierPath(roundedRect: NSRect(x: 96, y: 96, width: 832, height: 832), xRadius: 188, yRadius: 188)
        NSGradient(starting: NSColor(srgbRed: 0.06, green: 0.08, blue: 0.13, alpha: 1),
                   ending: NSColor(srgbRed: 0.21, green: 0.27, blue: 0.34, alpha: 1))!.draw(in: square, angle: 90)
        NSColor.white.withAlphaComponent(0.2).setStroke()
        square.lineWidth = 7
        square.stroke()
        let shell = NSBezierPath(roundedRect: NSRect(x: 225, y: 274, width: 574, height: 476), xRadius: 82, yRadius: 82)
        shell.lineWidth = 48
        NSColor.white.setStroke()
        shell.stroke()
        for y in [433, 591] {
            let seam = NSBezierPath()
            seam.move(to: NSPoint(x: 225, y: y))
            seam.line(to: NSPoint(x: 799, y: y))
            seam.lineWidth = 37
            seam.stroke()
        }
        for y in [356, 512, 668] {
            let led = NSBezierPath(ovalIn: NSRect(x: 652, y: y - 36, width: 72, height: 72))
            let green = NSColor(srgbRed: 0.26, green: 0.96, blue: 0.61, alpha: 1)
            (y == 668 ? green : .white).setFill()
            led.fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        let file = ".build/rack.iconset/icon_\(points)x\(points)\(suffix).png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
    }
}

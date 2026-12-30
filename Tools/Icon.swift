// Build-time drawing of the launcher's Finder icon. No client artwork is used.
import AppKit

func tile(_ rect: NSRect, radius: CGFloat, top: NSColor, bottom: NSColor, shade: CGFloat) {
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(shade)
    shadow.shadowOffset = NSSize(width: 0, height: -14)
    shadow.shadowBlurRadius = 26
    shadow.set()
    bottom.setFill()
    path.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: bottom, ending: top)!.draw(in: path, angle: 90)
    NSColor.white.withAlphaComponent(0.28).setStroke()
    path.lineWidth = 4
    path.stroke()
}

func draw(size: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    let k = CGFloat(size) / 1024
    context.cgContext.scaleBy(x: k, y: k)
    let midnight = NSColor(srgbRed: 0.036, green: 0.091, blue: 0.19, alpha: 1)
    let slate = NSColor(srgbRed: 0.13, green: 0.23, blue: 0.40, alpha: 1)
    let mint = NSColor(srgbRed: 0.38, green: 1, blue: 0.82, alpha: 1)
    let aqua = NSColor(srgbRed: 0.01, green: 0.59, blue: 0.76, alpha: 1)
    tile(NSRect(x: 100, y: 100, width: 824, height: 824), radius: 190, top: slate, bottom: midnight, shade: 0.32)
    tile(NSRect(x: 228, y: 382, width: 432, height: 424), radius: 100, top: mint, bottom: aqua, shade: 0.18)
    tile(NSRect(x: 364, y: 218, width: 432, height: 436), radius: 100, top: .white,
         bottom: NSColor(srgbRed: 0.82, green: 0.91, blue: 1, alpha: 1), shade: 0.36)

    let base = NSFont.systemFont(ofSize: 348, weight: .heavy)
    let rounded = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 348) } ?? base
    let numeral = NSAttributedString(string: "2", attributes: [.font: rounded, .foregroundColor: midnight])
    numeral.draw(at: NSPoint(x: 580 - numeral.size().width / 2, y: 436 - rounded.capHeight / 2 + rounded.descender))
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

func chunk(_ tag: String, _ bytes: Data) -> Data {
    var length = UInt32(bytes.count + 8).bigEndian
    return Data(tag.utf8) + withUnsafeBytes(of: &length) { Data($0) } + bytes
}

var contents = Data()
for (type, side) in [("icp4", 16), ("icp5", 32), ("ic11", 32), ("ic12", 64), ("ic07", 128),
                     ("ic08", 256), ("ic13", 256), ("ic09", 512), ("ic14", 512), ("ic10", 1024)] {
    contents += chunk(type, draw(size: side))
}
try chunk("icns", contents).write(to: URL(fileURLWithPath: CommandLine.arguments[1]), options: .atomic)

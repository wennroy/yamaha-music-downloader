import AppKit

let dir = URL(fileURLWithPath: CommandLine.arguments[1])
let image = NSImage(size: NSSize(width: 1024, height: 1024), flipped: false) { _ in
  func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
  }
  let border = box(104, 104, 816, 816, 189)
  NSGradient(
    starting: NSColor(srgbRed: 0.02, green: 0.20, blue: 0.68, alpha: 1),
    ending: NSColor(srgbRed: 0.25, green: 0.77, blue: 1, alpha: 1))!.draw(in: border, angle: 70)
  NSColor.white.withAlphaComponent(0.35).setStroke()
  border.lineWidth = 6
  border.stroke()
  NSColor(srgbRed: 0.035, green: 0.11, blue: 0.30, alpha: 1).setFill()
  box(191, 202, 642, 360, 50).fill()
  for i in 0..<5 {
    let key = box(208 + 123 * Double(i), 221, 116, 314, 22)
    NSGradient(starting: .white, ending: NSColor(white: 0.85, alpha: 1))!.draw(in: key, angle: 90)
  }
  for i in [1, 2, 4] {
    let key = box(204 + 123 * Double(i) - 38, 351, 76, 204, 13)
    NSGradient(starting: NSColor(white: 0.05, alpha: 1), ending: NSColor(white: 0.21, alpha: 1))!
      .draw(in: key, angle: 90)
  }
  let arrows = NSBezierPath()
  for (x, dy) in [(397.0, 1.0), (627.0, -1.0)] {
    arrows.move(to: NSPoint(x: x, y: 700 - 88 * dy))
    arrows.line(to: NSPoint(x: x, y: 700 + 88 * dy))
    arrows.move(to: NSPoint(x: x - 74, y: 700 + 14 * dy))
    arrows.line(to: NSPoint(x: x, y: 700 + 88 * dy))
    arrows.line(to: NSPoint(x: x + 74, y: 700 + 14 * dy))
  }
  NSColor.white.setStroke()
  arrows.lineCapStyle = .round
  arrows.lineJoinStyle = .round
  arrows.lineWidth = 49
  arrows.stroke()
  return true
}
for n in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let size = n * scale
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
      bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    image.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
    NSGraphicsContext.restoreGraphicsState()
    let name = "icon_\(n)x\(n)" + (scale == 2 ? "@2x" : "") + ".png"
    try bitmap.representation(using: .png, properties: [:])!.write(
      to: dir.appendingPathComponent(name))
  }
}

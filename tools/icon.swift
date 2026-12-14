import AppKit
// Rainsus's placeholder icon (run: swift tools/icon.swift app/Rainsus/Assets.xcassets/AppIcon.appiconset/icon.png):
// the page's rain blue as the field, five white columns of different heights, one of them outlined (sources split).
let S = 1024.0
let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.translateBy(x: 0, y: S); ctx.scaleBy(x: 1, y: -1)   // top-left origin
func c(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor { CGColor(srgbRed: r/255, green: g/255, blue: b/255, alpha: a) }
ctx.setFillColor(c(0x15, 0x65, 0xc0)); ctx.fill(CGRect(x: 0, y: 0, width: S, height: S))   // --rain, light
let base = 780.0, w = 112.0, gap = 40.0, x0 = (S - 5 * w - 4 * gap) / 2
let heights = [150.0, 330.0, 470.0, 260.0, 120.0], outlined = 2
for (i, h) in heights.enumerated() {
  let r = CGRect(x: x0 + Double(i) * (w + gap), y: base - h, width: w, height: h)
  if i == outlined {
    let line = 22.0, inset = r.insetBy(dx: line / 2, dy: line / 2)
    ctx.setFillColor(c(255, 255, 255, 0.14)); ctx.addPath(CGPath(roundedRect: inset, cornerWidth: 14, cornerHeight: 14, transform: nil)); ctx.fillPath()
    ctx.setStrokeColor(c(255, 255, 255)); ctx.setLineWidth(line)
    ctx.addPath(CGPath(roundedRect: inset, cornerWidth: 14, cornerHeight: 14, transform: nil)); ctx.strokePath()
  } else {
    ctx.setFillColor(c(255, 255, 255)); ctx.addPath(CGPath(roundedRect: r, cornerWidth: 18, cornerHeight: 18, transform: nil)); ctx.fillPath()
  }
}
let img = ctx.makeImage()!
try! NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))

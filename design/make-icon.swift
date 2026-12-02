// Draws the app icon (two concentric gradient rings on a dark squircle, like the menu bar item)
// and writes app/Resources/AppIcon.icns.
//
//   swift design/make-icon.swift [output.icns]
import AppKit
import SwiftUI

func rgb(_ v: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: a)
}

let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func gradient(_ a: UInt32, _ b: UInt32) -> CGGradient {
    CGGradient(colorsSpace: sRGB, colors: [rgb(a), rgb(b)] as CFArray, locations: [0, 1])!
}

/// One ring: faint track, then the used arc from 12 o'clock clockwise, with a soft glow.
func ring(_ ctx: CGContext, center c: CGPoint, radius r: CGFloat, width w: CGFloat, fraction: CGFloat, stops: (UInt32, UInt32)) {
    ctx.saveGState()
    ctx.addArc(center: c, radius: r, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.setLineWidth(w)
    ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.08))
    ctx.strokePath()
    ctx.restoreGState()

    let arc = CGMutablePath()
    arc.addArc(center: c, radius: r, startAngle: .pi / 2, endAngle: .pi / 2 - .pi * 2 * fraction, clockwise: true)
    let stroke = arc.copy(strokingWithWidth: w, lineCap: .round, lineJoin: .round, miterLimit: 1)

    ctx.saveGState()   // glow
    ctx.setShadow(offset: .zero, blur: w * 0.55, color: rgb(stops.1, 0.55))
    ctx.addPath(stroke)
    ctx.setFillColor(rgb(stops.1))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()   // gradient fill
    ctx.addPath(stroke)
    ctx.clip()
    ctx.drawLinearGradient(gradient(stops.0, stops.1), start: CGPoint(x: c.x - r, y: c.y + r), end: CGPoint(x: c.x + r, y: c.y - r), options: [])
    ctx.restoreGState()
}

func drawIcon(pixels: Int) -> CGImage {
    let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                        space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let k = CGFloat(pixels) / 1024
    ctx.scaleBy(x: k, y: k)   // draw in 1024-point space

    // macOS icon grid: an 824 squircle centred in the 1024 canvas.
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let squircle = RoundedRectangle(cornerRadius: 185, style: .continuous).path(in: tile).cgPath

    ctx.saveGState()   // drop shadow
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: CGColor(gray: 0, alpha: 0.35))
    ctx.addPath(squircle)
    ctx.setFillColor(rgb(0x0B0C10))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()   // background: deep graphite, lighter at the top
    ctx.addPath(squircle)
    ctx.clip()
    ctx.drawLinearGradient(gradient(0x252833, 0x0B0C10), start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    ctx.drawRadialGradient(CGGradient(colorsSpace: sRGB, colors: [rgb(0x22D3EE, 0.10), rgb(0x22D3EE, 0)] as CFArray, locations: [0, 1])!,
                           startCenter: CGPoint(x: 512, y: 512), startRadius: 0, endCenter: CGPoint(x: 512, y: 512), endRadius: 400, options: [])
    // inner edge highlight
    ctx.addPath(squircle)
    ctx.setLineWidth(6)
    ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.10))
    ctx.strokePath()
    ctx.restoreGState()

    let c = CGPoint(x: 512, y: 512)
    ring(ctx, center: c, radius: 268, width: 88, fraction: 0.72, stops: (0x22D3EE, 0x34D399))   // 5h: cyan → emerald
    ring(ctx, center: c, radius: 152, width: 88, fraction: 0.46, stops: (0x818CF8, 0xC084FC))   // week: indigo → violet
    return ctx.makeImage()!
}

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "app/Resources/AppIcon.icns"
let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon-\(getpid()).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let rep = NSBitmapImageRep(cgImage: drawIcon(pixels: base * scale))
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try rep.representation(using: .png, properties: [:])!.write(to: iconset.appendingPathComponent(name))
    }
}

let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", out]
try p.run()
p.waitUntilExit()
try? FileManager.default.removeItem(at: iconset)
guard p.terminationStatus == 0 else { fatalError("iconutil failed") }
print("Wrote \(out)")

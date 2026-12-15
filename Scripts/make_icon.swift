import AppKit
import CoreGraphics
import Foundation

let outputDir = CommandLine.arguments[1]
let fm = FileManager.default
try fm.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

let sizes: [(Int, String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png")
]

func renderIcon(size: Int, to path: String) throws {
    let s = CGFloat(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        throw NSError(domain: "IconGen", code: 1)
    }

    let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx

    // Apple HIG icon grid uses ~10% inset for rounded-rect squircle
    let inset = s * 0.10
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = rect.width * 0.225
    let bgPath = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)

    // Subtle outer drop shadow
    NSGraphicsContext.saveGraphicsState()
    let outerShadow = NSShadow()
    outerShadow.shadowColor = NSColor.black.withAlphaComponent(0.32)
    outerShadow.shadowOffset = NSSize(width: 0, height: -s * 0.02)
    outerShadow.shadowBlurRadius = s * 0.04
    outerShadow.set()
    NSColor(calibratedRed: 0.18, green: 0.22, blue: 0.52, alpha: 1.0).setFill()
    bgPath.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Deep indigo-to-violet gradient fill
    let gradient = NSGradient(
        starting: NSColor(calibratedRed: 0.31, green: 0.41, blue: 0.96, alpha: 1.0),
        ending: NSColor(calibratedRed: 0.24, green: 0.19, blue: 0.62, alpha: 1.0)
    )
    gradient?.draw(in: bgPath, angle: -65)

    // Soft radial top glow clipped inside squircle
    NSGraphicsContext.saveGraphicsState()
    bgPath.addClip()
    let glowCenter = NSPoint(x: s * 0.35, y: s * 0.85)
    let glow = NSGradient(
        starting: NSColor.white.withAlphaComponent(0.22),
        ending: NSColor.white.withAlphaComponent(0.0)
    )
    glow?.draw(fromCenter: glowCenter, radius: 0, toCenter: glowCenter, radius: s * 0.72, options: [])
    NSGraphicsContext.restoreGraphicsState()

    // Crisp inner rim highlight
    NSColor.white.withAlphaComponent(0.26).setStroke()
    bgPath.lineWidth = max(1.0, s * 0.014)
    bgPath.stroke()

    // Draw "字" glyph centered slightly higher to leave room for delicate accent bar
    let font = NSFont(name: "PingFangSC-Semibold", size: s * 0.50)
        ?? NSFont.systemFont(ofSize: s * 0.50, weight: .semibold)
    let textShadow = NSShadow()
    textShadow.shadowColor = NSColor.black.withAlphaComponent(0.25)
    textShadow.shadowOffset = NSSize(width: 0, height: -s * 0.015)
    textShadow.shadowBlurRadius = s * 0.03

    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor.white,
        .shadow: textShadow
    ]
    let str = NSAttributedString(string: "字", attributes: attrs)
    let textSize = str.size()
    let textPoint = NSPoint(
        x: (s - textSize.width) / 2.0,
        y: (s - textSize.height) / 2.0 + s * 0.055
    )
    str.draw(at: textPoint)

    // Delicate glowing cyan-indigo underline/cursor accent bar beneath glyph
    let barWidth = rect.width * 0.34
    let barHeight = max(1.5, s * 0.042)
    let barRect = CGRect(
        x: (s - barWidth) / 2.0,
        y: rect.minY + rect.height * 0.14,
        width: barWidth,
        height: barHeight
    )
    let barPath = NSBezierPath(roundedRect: barRect, xRadius: barHeight / 2.0, yRadius: barHeight / 2.0)
    let barGradient = NSGradient(
        starting: NSColor(calibratedRed: 0.45, green: 0.90, blue: 1.0, alpha: 0.95),
        ending: NSColor(calibratedRed: 0.65, green: 0.78, blue: 1.0, alpha: 0.95)
    )
    barGradient?.draw(in: barPath, angle: 0)

    NSGraphicsContext.restoreGraphicsState()

    guard let cgImage = ctx.makeImage() else {
        throw NSError(domain: "IconGen", code: 2)
    }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "IconGen", code: 3)
    }
    try pngData.write(to: URL(fileURLWithPath: path))
}

for (size, filename) in sizes {
    try renderIcon(size: size, to: (outputDir as NSString).appendingPathComponent(filename))
}

import Foundation
import AppKit
import Vision
import CoreImage

guard CommandLine.arguments.count >= 3 else {
    fputs("Usage: swift extract_frog_alpha.swift <input_image> <output_png> [size]\n", stderr)
    exit(1)
}

let inputPath = CommandLine.arguments[1]
let outputPath = CommandLine.arguments[2]
let targetSize = CommandLine.arguments.count >= 4 ? (Int(CommandLine.arguments[3]) ?? 512) : 512

guard let inputCI = CIImage(contentsOf: URL(fileURLWithPath: inputPath)) else {
    fputs("Failed to load input image: \(inputPath)\n", stderr)
    exit(1)
}

let handler = VNImageRequestHandler(ciImage: inputCI, options: [:])
let request = VNGenerateForegroundInstanceMaskRequest()
try handler.perform([request])

guard let observation = request.results?.first else {
    fputs("No foreground mask found for \(inputPath)\n", stderr)
    exit(1)
}

let maskPixelBuffer = try observation.generateScaledMaskForImage(
    forInstances: observation.allInstances,
    from: handler
)
let maskCI = CIImage(cvPixelBuffer: maskPixelBuffer)

let filter = CIFilter(name: "CIBlendWithMask")!
filter.setValue(inputCI, forKey: kCIInputImageKey)
filter.setValue(CIImage.empty(), forKey: kCIInputBackgroundImageKey)
filter.setValue(maskCI, forKey: kCIInputMaskImageKey)

guard let maskedCI = filter.outputImage else {
    fputs("Failed to apply mask\n", stderr)
    exit(1)
}

let ciContext = CIContext(options: [.useSoftwareRenderer: false])
guard let fullCG = ciContext.createCGImage(maskedCI, from: inputCI.extent) else {
    fputs("Failed to create CGImage\n", stderr)
    exit(1)
}

let width = fullCG.width
let height = fullCG.height

// Read RGBA pixels to compute tight bounding box of non-transparent foreground
var rgba = [UInt8](repeating: 0, count: width * height * 4)
let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let readCtx = CGContext(
    data: &rgba,
    width: width,
    height: height,
    bitsPerComponent: 8,
    bytesPerRow: width * 4,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fputs("Failed to allocate read context\n", stderr)
    exit(1)
}
readCtx.draw(fullCG, in: CGRect(x: 0, y: 0, width: width, height: height))

var minX = width
var minY = height
var maxX = 0
var maxY = 0
for y in 0..<height {
    for x in 0..<width {
        let a = rgba[(y * width + x) * 4 + 3]
        if a > 16 {
            if x < minX { minX = x }
            if x > maxX { maxX = x }
            if y < minY { minY = y }
            if y > maxY { maxY = y }
        }
    }
}

guard maxX > minX, maxY > minY else {
    fputs("Empty foreground bounding box for \(inputPath)\n", stderr)
    exit(1)
}

let cropRect = CGRect(
    x: minX,
    y: minY,
    width: maxX - minX + 1,
    height: maxY - minY + 1
)
guard let croppedCG = fullCG.cropping(to: cropRect) else {
    fputs("Failed to crop CGImage\n", stderr)
    exit(1)
}

// Fit nicely inside targetSize x targetSize with ~5% padding, aligned near bottom so frogs stand evenly
guard let outCtx = CGContext(
    data: nil,
    width: targetSize,
    height: targetSize,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fputs("Failed to create output context\n", stderr)
    exit(1)
}
outCtx.interpolationQuality = .high

let pad = CGFloat(targetSize) * 0.05
let avail = CGFloat(targetSize) - pad * 2
let cw = CGFloat(croppedCG.width)
let ch = CGFloat(croppedCG.height)
let scale = min(avail / cw, avail / ch)
let drawW = cw * scale
let drawH = ch * scale
let drawX = (CGFloat(targetSize) - drawW) / 2.0
let drawY = pad + (avail - drawH) * 0.12 // gently bottom-weighted so all frogs share a consistent baseline

outCtx.draw(croppedCG, in: CGRect(x: drawX, y: drawY, width: drawW, height: drawH))

guard let finalCG = outCtx.makeImage() else {
    fputs("Failed to finalize CGImage\n", stderr)
    exit(1)
}
let rep = NSBitmapImageRep(cgImage: finalCG)
guard let pngData = rep.representation(using: .png, properties: [:]) else {
    fputs("Failed to encode PNG\n", stderr)
    exit(1)
}

let outURL = URL(fileURLWithPath: outputPath)
try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try pngData.write(to: outURL)
print("Extracted \(outURL.lastPathComponent): \(targetSize)x\(targetSize) (crop \(Int(cw))x\(Int(ch)))")

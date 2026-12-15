import SwiftUI
import AppKit

/// Loads 512px transparent 3D Milky Family (奶家人) PNG assets from the app bundle
/// (with local Resources/Frogs fallback for CLI/preview builds).
@MainActor
enum FrogAssetLoader {
    private static var cache: [String: NSImage] = [:]

    static func image(named name: String) -> NSImage? {
        if let cached = cache[name] {
            return cached
        }

        var candidateURLs: [URL] = []
        if let bundleURL = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Frogs") {
            candidateURLs.append(bundleURL)
        }
        if let bundleFlat = Bundle.main.url(forResource: name, withExtension: "png") {
            candidateURLs.append(bundleFlat)
        }
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        candidateURLs.append(cwd.appendingPathComponent("Resources/Frogs/\(name).png"))

        for url in candidateURLs where FileManager.default.fileExists(atPath: url.path) {
            if let img = NSImage(contentsOf: url) {
                cache[name] = img
                return img
            }
        }
        return nil
    }
}

/// Renders high-definition 3D Milky Family (奶家人) collectible figurines with optional
/// heavenly wings/halo (Lv.5 奶天使) and golden divine crown/aura (Lv.6 奶神).
struct MilkFrogView: View {
    let tier: FrogTier
    let size: CGFloat
    var isUnlocked: Bool = true
    var isSquished: Bool = false

    var body: some View {
        ZStack(alignment: .bottom) {
            // Lv.6 奶神 radiant golden-rainbow divine aura
            if isUnlocked && tier == .god {
                Circle()
                    .fill(
                        AngularGradient(
                            colors: [
                                Color(red: 1.0, green: 0.85, blue: 0.36),
                                Color(red: 1.0, green: 0.56, blue: 0.62),
                                Color(red: 0.55, green: 0.88, blue: 0.98),
                                Color(red: 0.52, green: 0.92, blue: 0.64),
                                Color(red: 1.0, green: 0.85, blue: 0.36)
                            ],
                            center: .center
                        )
                    )
                    .mask(
                        RadialGradient(
                            colors: [.white, .white.opacity(0.50), .clear],
                            center: .center,
                            startRadius: size * 0.16,
                            endRadius: size * 0.52
                        )
                    )
                    .frame(width: size * 1.08, height: size * 1.08)
                    .opacity(0.65)
                    .offset(y: -size * 0.04)
            }

            // Lv.5 奶天使 soft feathered angel wings behind figurine
            if isUnlocked && tier == .angel {
                angelWings
                    .offset(y: -size * 0.24)
            }

            // Soft contact ground shadow
            Ellipse()
                .fill(Color.black.opacity(isUnlocked ? 0.16 : 0.08))
                .frame(width: size * 0.66, height: size * 0.10)
                .blur(radius: size * 0.025)
                .offset(y: size * 0.01)

            // Main 3D figurine (Nano Banana 512px transparent PNG)
            ZStack(alignment: .top) {
                if let nsImage = FrogAssetLoader.image(named: tier.assetName) {
                    if isUnlocked {
                        Image(nsImage: nsImage)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(contentMode: .fit)
                            .frame(width: figurineScale * size, height: figurineScale * size)
                            .offset(y: figurineVerticalOffset)
                    } else {
                        ZStack {
                            Image(nsImage: nsImage)
                                .resizable()
                                .renderingMode(.template)
                                .interpolation(.high)
                                .aspectRatio(contentMode: .fit)
                                .foregroundStyle(Color.secondary.opacity(0.24))
                                .frame(width: size * 0.88, height: size * 0.88)

                            Text("?")
                                .font(.system(size: size * 0.28, weight: .bold, design: .rounded))
                                .foregroundStyle(Color.secondary.opacity(0.65))
                                .offset(y: size * 0.04)
                        }
                    }
                } else {
                    Circle()
                        .fill(Color(red: 0.97, green: 0.82, blue: 0.36))
                        .frame(width: size * 0.78, height: size * 0.78)
                }

                // Lv.5 奶天使 floating golden halo
                if isUnlocked && tier == .angel {
                    Ellipse()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color(red: 1.0, green: 0.96, blue: 0.62), Color(red: 0.96, green: 0.74, blue: 0.18)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: max(2.0, size * 0.055)
                        )
                        .frame(width: size * 0.44, height: size * 0.13)
                        .shadow(color: Color(red: 1.0, green: 0.84, blue: 0.30).opacity(0.75), radius: size * 0.05)
                        .offset(y: size * 0.01)
                }

                // Lv.6 奶神 gleaming sculpted golden crown + twin sparkles
                if isUnlocked && tier == .god {
                    ZStack {
                        Image(systemName: "sparkles")
                            .font(.system(size: size * 0.16, weight: .bold))
                            .foregroundStyle(Color(red: 1.0, green: 0.90, blue: 0.44))
                            .offset(x: -size * 0.36, y: size * 0.10)

                        Image(systemName: "sparkles")
                            .font(.system(size: size * 0.13, weight: .bold))
                            .foregroundStyle(Color(red: 0.66, green: 0.90, blue: 1.0))
                            .offset(x: size * 0.36, y: size * 0.08)

                        Path { p in
                            let w = size * 0.40
                            let h = size * 0.20
                            p.move(to: CGPoint(x: w * 0.10, y: h))
                            p.addLine(to: CGPoint(x: 0, y: h * 0.22))
                            p.addLine(to: CGPoint(x: w * 0.28, y: h * 0.54))
                            p.addLine(to: CGPoint(x: w * 0.50, y: 0))
                            p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.54))
                            p.addLine(to: CGPoint(x: w, y: h * 0.22))
                            p.addLine(to: CGPoint(x: w * 0.90, y: h))
                            p.closeSubpath()
                        }
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 1.0, green: 0.94, blue: 0.50), Color(red: 0.90, green: 0.60, blue: 0.10)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            Circle()
                                .fill(Color(red: 0.96, green: 0.24, blue: 0.52))
                                .frame(width: size * 0.065, height: size * 0.065)
                                .offset(y: size * 0.035)
                        )
                        .frame(width: size * 0.40, height: size * 0.20)
                        .shadow(color: Color.orange.opacity(0.55), radius: size * 0.05)
                    }
                    .offset(y: -size * 0.01)
                }
            }
            .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
        .scaleEffect(x: isSquished ? 1.13 : 1.0, y: isSquished ? 0.87 : 1.0, anchor: .bottom)
        .animation(.spring(response: 0.28, dampingFraction: 0.46), value: isSquished)
    }

    private var figurineScale: CGFloat {
        switch tier {
        case .angel, .god:
            return 0.84
        default:
            return 0.94
        }
    }

    private var figurineVerticalOffset: CGFloat {
        switch tier {
        case .angel, .god:
            return size * 0.14
        default:
            return size * 0.04
        }
    }

    private var angelWings: some View {
        HStack(spacing: size * 0.40) {
            singleWing(flipped: false)
            singleWing(flipped: true)
        }
    }

    private func singleWing(flipped: Bool) -> some View {
        ZStack {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color.white, Color(red: 0.88, green: 0.94, blue: 1.0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size * 0.26, height: size * 0.12)
                .rotationEffect(.degrees(flipped ? 28 : -28))

            Capsule()
                .fill(Color.white.opacity(0.92))
                .frame(width: size * 0.20, height: size * 0.09)
                .rotationEffect(.degrees(flipped ? 10 : -10))
                .offset(x: flipped ? -size * 0.02 : size * 0.02, y: size * 0.06)
        }
        .shadow(color: Color(red: 0.55, green: 0.78, blue: 1.0).opacity(0.40), radius: size * 0.04)
    }
}

/// Crisp monochrome template silhouette of the Milk Frog for the macOS menu bar.
@MainActor
enum MenuBarFrogIcon {
    static func makeTemplateImage() -> NSImage {
        let size = NSSize(width: 16, height: 15)
        let image = NSImage(size: size, flipped: false) { rect in
            let w = rect.width
            let h = rect.height
            let body = NSBezierPath()
            body.move(to: NSPoint(x: w * 0.50, y: h * 0.90))
            body.curve(
                to: NSPoint(x: w * 0.93, y: h * 0.38),
                controlPoint1: NSPoint(x: w * 0.78, y: h * 0.90),
                controlPoint2: NSPoint(x: w * 0.94, y: h * 0.64)
            )
            body.curve(
                to: NSPoint(x: w * 0.50, y: h * 0.07),
                controlPoint1: NSPoint(x: w * 0.92, y: h * 0.14),
                controlPoint2: NSPoint(x: w * 0.74, y: h * 0.07)
            )
            body.curve(
                to: NSPoint(x: w * 0.07, y: h * 0.38),
                controlPoint1: NSPoint(x: w * 0.26, y: h * 0.07),
                controlPoint2: NSPoint(x: w * 0.08, y: h * 0.14)
            )
            body.curve(
                to: NSPoint(x: w * 0.50, y: h * 0.90),
                controlPoint1: NSPoint(x: w * 0.06, y: h * 0.64),
                controlPoint2: NSPoint(x: w * 0.22, y: h * 0.90)
            )
            body.close()

            let eyeR: CGFloat = 1.9
            let leftEye = NSBezierPath(ovalIn: NSRect(x: w * 0.33 - eyeR, y: h * 0.57 - eyeR, width: eyeR * 2, height: eyeR * 2))
            let rightEye = NSBezierPath(ovalIn: NSRect(x: w * 0.67 - eyeR, y: h * 0.57 - eyeR, width: eyeR * 2, height: eyeR * 2))

            body.append(leftEye)
            body.append(rightEye)
            body.windingRule = .evenOdd

            NSColor.black.setFill()
            body.fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}

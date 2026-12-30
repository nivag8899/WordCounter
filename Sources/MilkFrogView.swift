import SwiftUI
import AppKit

@MainActor
enum FrogAssetLoader {
    private static var cache: [String: NSImage] = [:]

    static func image(named name: String) -> NSImage? {
        if let cached = cache[name] { return cached }
        let bundled = Bundle.main.url(forResource: name, withExtension: "webp", subdirectory: "Frogs")
        // The standalone preview and test executables run from the project root.
        let local = URL(fileURLWithPath: "Resources/Frogs/\(name).webp")
        guard let image = NSImage(contentsOf: bundled ?? local) else { return nil }
        cache[name] = image
        return image
    }
}

struct MilkFrogView: View {
    let tier: FrogTier
    let size: CGFloat
    var isUnlocked = true

    var body: some View {
        Group {
            if let image = FrogAssetLoader.image(named: tier.assetName) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .saturation(isUnlocked ? 1 : 0)
                    .opacity(isUnlocked ? 1 : (size > 80 ? 0.62 : 0.31))
                    // Soften only the thumbnail edges on the two waist-up portraits.
                    .mask {
                        if size < 80 && (tier == .milkyFrog || tier == .powder) {
                            LinearGradient(stops: [.init(color: .white, location: 0.87),
                                                   .init(color: .clear, location: 1)],
                                           startPoint: .top, endPoint: .bottom)
                        } else {
                            Color.white
                        }
                    }
            } else {
                Image(systemName: "photo")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(tier.name)
    }
}

/// The selected portrait in the lifetime collection.
struct FamilyPortrait: View {
    let tier: FrogTier
    let size: CGFloat
    var lit = true

    var body: some View {
        MilkFrogView(tier: tier, size: size, isUnlocked: lit)
            .shadow(color: Color.brown.opacity(lit ? 0.15 : 0), radius: 9, x: 1, y: 5)
    }
}

/// Keep the eyes above the glass for each of the eleven different silhouettes.
struct CoverPortrait: View {
    let tier: FrogTier
    @Environment(\.colorScheme) private var scheme

    private var crop: (size: CGFloat, x: CGFloat, y: CGFloat, angle: Double) {
        switch tier {
        case .cat:       return (239, 75, 172, -15)
        case .babyFrog:  return (188, 84, 144, -11)
        case .bean:      return (158, 83, 137, -10)
        case .powder:    return (206, 75, 143, -7)
        case .egg:       return (191, 81, 144, -10)
        case .chick:     return (167, 74, 136, -6)
        case .mouse:     return (178, 87, 141, -9)
        case .milkyFrog: return (195, 78, 138, -4)
        case .angel:     return (153, 76, 124, -6)
        case .fish:      return (201, 76, 149, -10)
        case .god:       return (174, 69, 126, 0)
        }
    }

    var body: some View {
        let c = crop
        let image = MilkFrogView(tier: tier, size: c.size)
            .rotationEffect(.degrees(c.angle))
            .position(x: 208 + c.x, y: c.y)
        ZStack {
            image.mask(alignment: .top) {
                LinearGradient(stops: [.init(color: .white, location: 0.89), .init(color: .clear, location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 187)
            }
            image.blur(radius: 9).opacity(scheme == .dark ? 0.50 : 0.86)
                .mask(alignment: .bottom) {
                    LinearGradient(colors: [.white, .white.opacity(0.92), .clear],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: 66)
                }
        }
        .shadow(color: Color.brown.opacity(0.08), radius: 9, y: 4)
    }
}

struct PortraitLight: View {
    let tier: FrogTier
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        let hue = tier == .powder ? Color(red: 1, green: 0.59, blue: 0.73)
                                  : Color(red: 1, green: 0.77, blue: 0.22)
        ZStack {
            (dark ? Color(white: 0.09) : Color(white: 0.995)).opacity(0.56)
            RadialGradient(colors: [hue.opacity(dark ? 0.18 : 0.25), hue.opacity(0)],
                           center: UnitPoint(x: 0.87, y: 0.67), startRadius: 5, endRadius: 190)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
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

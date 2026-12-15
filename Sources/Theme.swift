import SwiftUI
import AppKit

enum AccentTheme: String, Codable, CaseIterable, Identifiable {
    case indigo
    case emerald
    case sunset
    case graphite

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .indigo: return "极光紫蓝"
        case .emerald: return "翡翠青绿"
        case .sunset: return "落日珊瑚"
        case .graphite: return "石墨极简"
        }
    }

    func primaryColor(isDark: Bool) -> Color {
        switch self {
        case .indigo:
            return isDark ? Color(red: 0.45, green: 0.54, blue: 1.0) : Color(red: 0.34, green: 0.43, blue: 0.96)
        case .emerald:
            return isDark ? Color(red: 0.20, green: 0.83, blue: 0.60) : Color(red: 0.06, green: 0.72, blue: 0.50)
        case .sunset:
            return isDark ? Color(red: 0.99, green: 0.53, blue: 0.32) : Color(red: 0.95, green: 0.43, blue: 0.20)
        case .graphite:
            return isDark ? Color(red: 0.80, green: 0.84, blue: 0.90) : Color(red: 0.28, green: 0.33, blue: 0.41)
        }
    }

    func secondaryColor(isDark: Bool) -> Color {
        switch self {
        case .indigo:
            return isDark ? Color(red: 0.60, green: 0.44, blue: 0.98) : Color(red: 0.49, green: 0.35, blue: 0.95)
        case .emerald:
            return isDark ? Color(red: 0.14, green: 0.73, blue: 0.95) : Color(red: 0.05, green: 0.62, blue: 0.88)
        case .sunset:
            return isDark ? Color(red: 0.96, green: 0.34, blue: 0.64) : Color(red: 0.91, green: 0.26, blue: 0.56)
        case .graphite:
            return isDark ? Color(red: 0.58, green: 0.64, blue: 0.72) : Color(red: 0.42, green: 0.47, blue: 0.55)
        }
    }

    func gradient(isDark: Bool) -> LinearGradient {
        LinearGradient(
            colors: [primaryColor(isDark: isDark), secondaryColor(isDark: isDark)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    func verticalBarGradient(isDark: Bool) -> LinearGradient {
        LinearGradient(
            colors: [primaryColor(isDark: isDark), secondaryColor(isDark: isDark)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    func ringGradient(isDark: Bool, goalAchieved: Bool) -> AngularGradient {
        if goalAchieved {
            let mint = Color(red: 0.16, green: 0.84, blue: 0.56)
            let cyan = Color(red: 0.15, green: 0.76, blue: 0.92)
            return AngularGradient(
                gradient: Gradient(colors: [mint, cyan, mint]),
                center: .center,
                startAngle: .degrees(0),
                endAngle: .degrees(360)
            )
        }
        return AngularGradient(
            gradient: Gradient(colors: [
                primaryColor(isDark: isDark),
                secondaryColor(isDark: isDark),
                primaryColor(isDark: isDark)
            ]),
            center: .center,
            startAngle: .degrees(0),
            endAngle: .degrees(360)
        )
    }

    var swatchGradient: LinearGradient {
        LinearGradient(
            colors: [primaryColor(isDark: false), secondaryColor(isDark: false)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    func heatmapColor(level: Int, isDark: Bool) -> Color {
        let clamped = max(0, min(4, level))
        if clamped == 0 {
            return isDark ? Color.white.opacity(0.065) : Color.black.opacity(0.055)
        }
        let base = primaryColor(isDark: isDark)
        switch clamped {
        case 1: return base.opacity(isDark ? 0.30 : 0.24)
        case 2: return base.opacity(isDark ? 0.54 : 0.48)
        case 3: return base.opacity(isDark ? 0.78 : 0.74)
        default: return secondaryColor(isDark: isDark)
        }
    }

    func appRankFill(rank: Int, isDark: Bool) -> AnyShapeStyle {
        switch rank {
        case 0:
            return AnyShapeStyle(gradient(isDark: isDark))
        case 1:
            return AnyShapeStyle(primaryColor(isDark: isDark).opacity(isDark ? 0.72 : 0.68))
        case 2:
            return AnyShapeStyle(secondaryColor(isDark: isDark).opacity(isDark ? 0.62 : 0.56))
        default:
            return AnyShapeStyle(isDark ? Color.white.opacity(0.28) : Color.black.opacity(0.22))
        }
    }
}

enum StatusBarStyle: String, Codable, CaseIterable, Identifiable {
    case ringAndCount
    case iconAndCount
    case minimal

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .ringAndCount: return "进度环"
        case .iconAndCount: return "经典"
        case .minimal: return "极简"
        }
    }
}

@MainActor
enum AppIconCache {
    private static var cache: [String: NSImage] = [:]
    private static var missed: Set<String> = []

    static func icon(forBundleID bundleID: String) -> NSImage? {
        if let cached = cache[bundleID] {
            return cached
        }
        if missed.contains(bundleID) {
            return nil
        }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            missed.insert(bundleID)
            return nil
        }
        let img = NSWorkspace.shared.icon(forFile: url.path)
        cache[bundleID] = img
        return img
    }
}

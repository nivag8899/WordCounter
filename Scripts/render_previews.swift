import AppKit
import SwiftUI
import Foundation

@MainActor
func makeMockStore(
    counts35: [Int],
    now: Date,
    countMode: CountMode = .words,
    hasPermission: Bool = true,
    extraApps: Bool = false,
    largeStress: Bool = false,
    liveWPM: Int = 0
) -> StatsStore {
    let df = DateFormatter()
    df.calendar = Calendar(identifier: .gregorian)
    df.locale = Locale(identifier: "en_US_POSIX")
    df.timeZone = TimeZone.current
    df.dateFormat = "yyyy-MM-dd"

    let cal = Calendar(identifier: .gregorian)
    let today = cal.startOfDay(for: now)

    var days: [String: DayStats] = [:]
    for (idx, total) in counts35.enumerated() {
        let offset = (counts35.count - 1) - idx
        if let date = cal.date(byAdding: .day, value: -offset, to: today) {
            let key = df.string(from: date)
            let cjk = Int(Double(total) * 0.78)
            let engWords = total - cjk
            let engChars = engWords * 5
            let other = max(0, total / 15)
            let keys = Int(Double(total) * 2.65)

            var hourlyW = Array(repeating: 0, count: 24)
            var hourlyC = Array(repeating: 0, count: 24)
            if total > 0 {
                let weights: [(Int, Double)] = [
                    (9, 0.08), (10, 0.14), (11, 0.11), (13, 0.06),
                    (14, 0.21), (15, 0.13), (16, 0.09), (17, 0.05),
                    (19, 0.04), (20, 0.06), (21, 0.03)
                ]
                let charTotal = cjk + engChars + other
                for (h, w) in weights {
                    hourlyW[h] = Int(Double(total) * w)
                    hourlyC[h] = Int(Double(charTotal) * w)
                }
            }

            var apps: [String: AppWordStats] = [:]
            if total > 0 {
                var ratios: [(String, String, Double)] = [
                    ("com.apple.Notes", "备忘录", 0.44),
                    ("com.apple.Safari", "Safari 浏览器", 0.26),
                    ("com.apple.Terminal", "终端", 0.18),
                    ("com.apple.TextEdit", "文本编辑", 0.12)
                ]
                if largeStress && offset == 0 {
                    ratios = [
                        ("com.microsoft.VSCodeInsiders", "Visual Studio Code - Insiders", 0.48),
                        ("com.apple.Notes", "备忘录", 0.25),
                        ("com.apple.Safari", "Safari 浏览器", 0.17),
                        ("com.apple.Terminal", "终端", 0.10)
                    ]
                } else if extraApps {
                    ratios = [
                        ("com.apple.Notes", "备忘录", 0.36),
                        ("com.apple.Safari", "Safari 浏览器", 0.24),
                        ("com.apple.Terminal", "终端", 0.16),
                        ("com.apple.TextEdit", "文本编辑", 0.11),
                        ("com.apple.mail", "邮件", 0.08),
                        ("com.apple.finder", "访达", 0.05)
                    ]
                }
                for (bid, name, r) in ratios {
                    apps[bid] = AppWordStats(
                        name: name,
                        cjkChars: Int(Double(cjk) * r),
                        englishWords: Int(Double(engWords) * r),
                        englishChars: Int(Double(engChars) * r),
                        otherChars: Int(Double(other) * r),
                        keystrokes: Int(Double(keys) * r)
                    )
                }
            }

            days[key] = DayStats(
                cjkChars: cjk,
                englishWords: engWords,
                englishChars: engChars,
                otherChars: other,
                keystrokes: keys,
                apps: apps,
                hourlyWords: hourlyW,
                hourlyChars: hourlyC
            )
        }
    }

    let tmpURL = FileManager.default.temporaryDirectory.appendingPathComponent("preview-\(UUID().uuidString).json")
    let store = StatsStore(
        storageURL: tmpURL,
        launchAgentURL: nil,
        nowProvider: { now },
        observeSystemDayChanges: false,
        initialDays: days
    )
    store.countMode = countMode
    store.hasAccessibilityPermission = hasPermission
    store.currentWPM = liveWPM
    return store
}

/// Render the production SwiftUI views with synthetic data at Retina resolution.
@MainActor
func renderLiquidGlassPopover(view: PopoverView, isDark: Bool, to outputPath: String) throws {
    let surface = RoundedRectangle(cornerRadius: 24, style: .continuous)
    let panel = view
        .background(Color(white: isDark ? 0.14 : 0.98))
        .clipShape(surface)
        .overlay(surface.strokeBorder(.white.opacity(isDark ? 0.15 : 0.65), lineWidth: 1))
        .background(surface.fill(Color.black.opacity(0.23)).blur(radius: 13).offset(y: 8))
        .padding(25)
        .background(LinearGradient(colors: isDark ? [Color(white: 0.24), Color(white: 0.075)] :
                        [Color(red: 1, green: 0.91, blue: 0.73), Color(red: 0.88, green: 0.85, blue: 0.82)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))
        .environment(\.colorScheme, isDark ? .dark : .light)
        .environment(\.displayScale, 2)
    guard let png = ShareCardRenderer.renderSRGB(panel, scale: 2),
          let image = NSBitmapImageRep(data: png), image.pixelsWide == 788
    else { throw NSError(domain: "PreviewRender", code: 1) }
    try png.write(to: URL(fileURLWithPath: outputPath))
    print("\(outputPath) \(image.pixelsWide) × \(image.pixelsHigh)")
}

/// README cover. Use the same view and bundled portraits as the running app.
@MainActor
private func renderCover(store: StatsStore, to path: String) throws {
    let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
    let cover = ZStack(alignment: .topLeading) {
        LinearGradient(colors: [Color(red: 1, green: 0.985, blue: 0.95),
                                Color(red: 1, green: 0.91, blue: 0.70),
                                Color(red: 1, green: 0.76, blue: 0.28)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
        RadialGradient(colors: [.white.opacity(0.95), .clear], center: .topLeading, startRadius: 0, endRadius: 470)
        VStack(alignment: .leading, spacing: 5) {
            Text("WordCounter")
                .font(.system(size: 61, weight: .bold))
                .tracking(-2.6)
            Text("今天写了多少字？")
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(Color.black.opacity(0.68))
                .padding(.leading, 4)
        }
        .foregroundStyle(Color(white: 0.09))
        .padding(.top, 63)
        .padding(.leading, 48)

        MilkFrogView(tier: .milkyFrog, size: 411)
            .scaleEffect(x: -1, y: 1)
            .position(x: 235, y: 409)

        PopoverView(store: store, onRequestAccessibility: {}, onQuit: {})
            .background(Color(white: 0.99).opacity(0.90))
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(0.83), lineWidth: 1))
            .background(shape.fill(Color.brown.opacity(0.32)).blur(radius: 21).offset(y: 14))
            .offset(x: 454, y: 37)
    }
    .frame(width: 850, height: 536)
    .clipped()
    .environment(\.colorScheme, .light)
    .environment(\.displayScale, 2)
    guard let png = ShareCardRenderer.renderSRGB(cover, scale: 2)
    else { throw NSError(domain: "Cover", code: 1) }
    try png.write(to: URL(fileURLWithPath: path))
}

@main
struct PreviewGenerator {
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)

        let outDir = CommandLine.arguments[1]
        try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

        let now = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 18))!
        let cal = Calendar(identifier: .gregorian)
        let df = DateFormatter()
        df.calendar = cal
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone.current
        df.dateFormat = "yyyy-MM-dd"
        let threeDaysAgoKey = df.string(from: cal.date(byAdding: .day, value: -3, to: cal.startOfDay(for: now))!)

        let rich35: [Int] = [
            820, 1450, 2100, 0, 1680, 2400, 950,
            1900, 2250, 1100, 2600, 1780, 0, 620,
            2340, 1890, 2150, 1420, 2810, 1340, 0,
            1560, 2480, 1920, 740, 2100, 1650, 0,
            1120, 2340, 890, 1840, 1450, 1920, 1_842
        ]

        // Dashboard previews use synthetic counts and system app names only.
        var light35 = rich35
        light35[light35.count - 1] = 3_196
        let store1 = makeMockStore(counts35: light35, now: now, extraApps: true)
        try renderCover(store: store1, to: "\(outDir)/cover.png")
        try renderLiquidGlassPopover(
            view: PopoverView(store: store1, onRequestAccessibility: {}, onQuit: {}),
            isDark: false,
            to: "\(outDir)/01_dashboard_light.png"
        )

        // 2. Dashboard Dark
        let store2 = makeMockStore(counts35: rich35.dropLast() + [2_642], now: now, extraApps: true, liveWPM: 46)
        try renderLiquidGlassPopover(
            view: PopoverView(store: store2, onRequestAccessibility: {}, onQuit: {}, initialInsightsTab: .apps),
            isDark: true,
            to: "\(outDir)/02_dashboard_dark.png"
        )

        // 3. Dashboard Dark - Trend 7-Day + Hovered Day
        let store3 = makeMockStore(counts35: rich35, now: now)
        try renderLiquidGlassPopover(
            view: PopoverView(
                store: store3,
                onRequestAccessibility: {},
                onQuit: {},
                initialInsightsTab: .trend,
                initialTrendSubMode: .sevenDays,
                initialHoveredDayKey: threeDaysAgoKey
            ),
            isDark: true,
            to: "\(outDir)/03_trend_dark.png"
        )

        // 4. Dashboard Dark - 5-Week Heatmap
        let store4 = makeMockStore(counts35: rich35, now: now)
        try renderLiquidGlassPopover(
            view: PopoverView(
                store: store4,
                onRequestAccessibility: {},
                onQuit: {},
                initialInsightsTab: .trend,
                initialTrendSubMode: .heatmap
            ),
            isDark: true,
            to: "\(outDir)/04_heatmap_dark.png"
        )

        // 5. Dashboard Light - 24h Hourly Rhythm
        let store5 = makeMockStore(counts35: rich35, now: now)
        try renderLiquidGlassPopover(
            view: PopoverView(
                store: store5,
                onRequestAccessibility: {},
                onQuit: {},
                initialInsightsTab: .hourly,
                initialHoveredHour: 14
            ),
            isDark: false,
            to: "\(outDir)/05_hourly_light.png"
        )

        // 6. Fully collected family
        let store6 = makeMockStore(counts35: Array(repeating: 2_400, count: 35), now: now)
        try renderLiquidGlassPopover(
            view: PopoverView(
                store: store6,
                onRequestAccessibility: {},
                onQuit: {},
                initialScreen: .frogDex
            ),
            isDark: true,
            to: "\(outDir)/06_frog_dex_dark.png"
        )

        // 7. Minimal Settings Dark
        let store7 = makeMockStore(counts35: rich35, now: now)
        try renderLiquidGlassPopover(
            view: PopoverView(
                store: store7,
                onRequestAccessibility: {},
                onQuit: {},
                initialScreen: .settings,
                initialShowResetConfirmation: true
            ),
            isDark: true,
            to: "\(outDir)/07_settings_dark.png"
        )

        // 8. Six simultaneous members and a long app name
        let huge35 = Array(repeating: 14000, count: 34) + [127_999]
        let store8 = makeMockStore(counts35: huge35, now: now, largeStress: true, liveWPM: 82)
        try renderLiquidGlassPopover(
            view: PopoverView(store: store8, onRequestAccessibility: {}, onQuit: {}, initialInsightsTab: .apps),
            isDark: true,
            to: "\(outDir)/08_king_stress_dark.png"
        )

        // 9. Unauthorized Empty Light State
        let zeros35 = Array(repeating: 0, count: 35)
        let store9 = makeMockStore(counts35: zeros35, now: now, hasPermission: false)
        try renderLiquidGlassPopover(
            view: PopoverView(store: store9, onRequestAccessibility: {}, onQuit: {}),
            isDark: false,
            to: "\(outDir)/09_permission_empty_light.png"
        )

        // 10. 4x Ultra-HD Shareable Daily Frog Card PNG
        let store10 = makeMockStore(counts35: light35, now: now, extraApps: true)
        guard let cardPNG = ShareCardRenderer.renderPNGData(store: store10, scale: 4) else {
            throw NSError(domain: "ShareCard", code: 1)
        }
        try cardPNG.write(to: URL(fileURLWithPath: "\(outDir)/10_share_card.png"))
        print("Rendered 4x UHD Share Card: \(cardPNG.count) bytes")

        let partial = makeMockStore(counts35: [18_000, 18_000, 5_700], now: now)
        try renderLiquidGlassPopover(
            view: PopoverView(store: partial, onRequestAccessibility: {}, onQuit: {}, initialScreen: .frogDex),
            isDark: false, to: "\(outDir)/11_partial.png"
        )
    }
}

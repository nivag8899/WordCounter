import AppKit
import SwiftUI
import Foundation

@MainActor
func makeMockStore(
    counts35: [Int],
    now: Date,
    countMode: CountMode = .words,
    pinyinMode: PinyinMode = .quanpin,
    dailyGoal: Int = 2000,
    accentTheme: AccentTheme = .indigo,
    statusBarStyle: StatusBarStyle = .ringAndCount,
    isPaused: Bool = false,
    hasPermission: Bool = true,
    largeAppsStressTest: Bool = false,
    extraApps: Bool = false,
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
                // Realistic workday writing curve peaking around 10am, 14pm, 20pm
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
                if largeAppsStressTest && offset == 0 {
                    let ratios: [(String, String, Double)] = [
                        ("com.microsoft.VSCodeInsiders", "Visual Studio Code - Insiders", 0.48),
                        ("com.apple.Notes", "备忘录", 0.25),
                        ("com.apple.Safari", "Safari 浏览器", 0.17),
                        ("com.apple.Terminal", "终端", 0.10)
                    ]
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
                } else {
                    var ratios: [(String, String, Double)] = [
                        ("com.apple.Notes", "备忘录", 0.44),
                        ("com.apple.Safari", "Safari 浏览器", 0.26),
                        ("com.apple.Terminal", "终端", 0.18),
                        ("com.apple.TextEdit", "文本编辑", 0.12)
                    ]
                    if extraApps {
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
    store.pinyinMode = pinyinMode
    store.dailyGoal = dailyGoal
    store.accentTheme = accentTheme
    store.statusBarStyle = statusBarStyle
    store.isPaused = isPaused
    store.hasAccessibilityPermission = hasPermission
    store.currentWPM = liveWPM
    return store
}

@MainActor
func renderPopover(
    view: PopoverView,
    isDark: Bool,
    to outputPath: String
) throws {
    let appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)!

    let container = NSView(frame: .zero)
    container.wantsLayer = true
    container.appearance = appearance

    let backdrop = NSVisualEffectView(frame: .zero)
    backdrop.material = .popover
    backdrop.blendingMode = .withinWindow
    backdrop.state = .active
    backdrop.wantsLayer = true
    backdrop.layer?.cornerRadius = 16
    backdrop.layer?.masksToBounds = true
    backdrop.layer?.backgroundColor = (isDark
        ? NSColor(calibratedRed: 0.115, green: 0.120, blue: 0.145, alpha: 1.0)
        : NSColor(calibratedRed: 0.945, green: 0.952, blue: 0.972, alpha: 1.0)
    ).cgColor
    backdrop.layer?.borderColor = (isDark
        ? NSColor.white.withAlphaComponent(0.14)
        : NSColor.black.withAlphaComponent(0.10)
    ).cgColor
    backdrop.layer?.borderWidth = 1.0

    let hosted = NSHostingView(rootView: view.environment(\.colorScheme, isDark ? .dark : .light))
    hosted.appearance = appearance
    hosted.translatesAutoresizingMaskIntoConstraints = false

    let fitting = hosted.fittingSize
    print("Preview \(URL(fileURLWithPath: outputPath).lastPathComponent): fittingSize = \(fitting.width) x \(fitting.height)")
    assert(abs(fitting.width - 344.0) < 1.0, "Expected width 344, got \(fitting.width)")

    let padding: CGFloat = 18
    let totalSize = NSSize(width: fitting.width + padding * 2, height: fitting.height + padding * 2)

    container.frame = NSRect(origin: .zero, size: totalSize)
    container.layer?.backgroundColor = (isDark
        ? NSColor(calibratedRed: 0.065, green: 0.070, blue: 0.088, alpha: 1.0)
        : NSColor(calibratedRed: 0.85, green: 0.875, blue: 0.92, alpha: 1.0)
    ).cgColor

    backdrop.frame = NSRect(x: padding, y: padding, width: fitting.width, height: fitting.height)
    hosted.frame = NSRect(origin: .zero, size: fitting)
    backdrop.addSubview(hosted)
    container.addSubview(backdrop)

    let window = NSWindow(
        contentRect: NSRect(origin: .zero, size: totalSize),
        styleMask: [.borderless],
        backing: .buffered,
        defer: false
    )
    window.isReleasedWhenClosed = false
    window.appearance = appearance
    window.isOpaque = false
    window.backgroundColor = .clear
    window.contentView = container
    window.layoutIfNeeded()
    container.layoutSubtreeIfNeeded()

    defer {
        window.orderOut(nil)
        window.contentView = nil
    }

    let scale = 2
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(totalSize.width) * scale,
        pixelsHigh: Int(totalSize.height) * scale,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw NSError(domain: "PreviewRender", code: 1)
    }
    rep.size = totalSize
    container.cacheDisplay(in: container.bounds, to: rep)

    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "PreviewRender", code: 2)
    }
    try pngData.write(to: URL(fileURLWithPath: outputPath))
}

@main
struct PreviewGenerator {
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)

        let outDir = CommandLine.arguments[1]
        try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

        let now = Date()
        let cal = Calendar(identifier: .gregorian)
        let df = DateFormatter()
        df.calendar = cal
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone.current
        df.dateFormat = "yyyy-MM-dd"
        let threeDaysAgoKey = df.string(from: cal.date(byAdding: .day, value: -3, to: cal.startOfDay(for: now))!)

        // Realistic 35-day history ending on a 6-day streak
        let rich35: [Int] = [
            820, 1450, 2100, 0, 1680, 2400, 950,
            1900, 2250, 1100, 2600, 1780, 0, 620,
            2340, 1890, 2150, 1420, 2810, 1340, 0,
            1560, 2480, 1920, 740, 2100, 1650, 0,
            1120, 2340, 890, 1840, 1450, 1920, 2486
        ]

        // 1. Dashboard Light - Apps tab (83% toward 3,000 goal)
        let store1 = makeMockStore(counts35: rich35, now: now, dailyGoal: 3000, accentTheme: .indigo, extraApps: true)
        try renderPopover(
            view: PopoverView(store: store1, onRequestAccessibility: {}, onQuit: {}),
            isDark: false,
            to: "\(outDir)/01_dashboard_light_apps.png"
        )

        // 2. Dashboard Dark - Apps tab (124% Goal Achieved!)
        let store2 = makeMockStore(counts35: rich35, now: now, dailyGoal: 2000, accentTheme: .indigo, extraApps: true)
        try renderPopover(
            view: PopoverView(store: store2, onRequestAccessibility: {}, onQuit: {}),
            isDark: true,
            to: "\(outDir)/02_dashboard_dark_apps.png"
        )

        // 3. Dashboard Dark - Trend 7-Day Bar Chart (with hover)
        let store3 = makeMockStore(counts35: rich35, now: now, dailyGoal: 2000, accentTheme: .indigo)
        try renderPopover(
            view: PopoverView(
                store: store3,
                onRequestAccessibility: {},
                onQuit: {},
                initialInsightsTab: .trend,
                initialTrendSubMode: .sevenDays,
                initialHoveredDayKey: threeDaysAgoKey
            ),
            isDark: true,
            to: "\(outDir)/03_dashboard_dark_trend.png"
        )

        // 4. Dashboard Dark - Trend 5-Week Heatmap
        let store4 = makeMockStore(counts35: rich35, now: now, dailyGoal: 2000, accentTheme: .indigo)
        try renderPopover(
            view: PopoverView(
                store: store4,
                onRequestAccessibility: {},
                onQuit: {},
                initialInsightsTab: .trend,
                initialTrendSubMode: .heatmap
            ),
            isDark: true,
            to: "\(outDir)/04_dashboard_dark_heatmap.png"
        )

        // 5. Dashboard Light - Hourly 24h Rhythm + Sunset Theme
        let store5 = makeMockStore(counts35: rich35, now: now, dailyGoal: 2500, accentTheme: .sunset)
        try renderPopover(
            view: PopoverView(
                store: store5,
                onRequestAccessibility: {},
                onQuit: {},
                initialInsightsTab: .hourly,
                initialHoveredHour: 14
            ),
            isDark: false,
            to: "\(outDir)/05_dashboard_light_hourly.png"
        )

        // 6. Settings Panel Dark (with inline reset confirmation)
        let store6 = makeMockStore(counts35: rich35, now: now, dailyGoal: 2000, accentTheme: .indigo)
        try renderPopover(
            view: PopoverView(
                store: store6,
                onRequestAccessibility: {},
                onQuit: {},
                initialShowSettings: true,
                initialShowResetConfirmation: true
            ),
            isDark: true,
            to: "\(outDir)/06_settings_dark.png"
        )

        // 7. Large Numbers + Long App Name + Live WPM + Emerald Theme Stress Test
        let huge35 = Array(repeating: 68000, count: 28) + [42100, 98300, 152000, 64800, 88200, 110400, 128450]
        let store7 = makeMockStore(
            counts35: huge35,
            now: now,
            countMode: .characters,
            dailyGoal: 50000,
            accentTheme: .emerald,
            largeAppsStressTest: true,
            liveWPM: 168
        )
        try renderPopover(
            view: PopoverView(store: store7, onRequestAccessibility: {}, onQuit: {}),
            isDark: true,
            to: "\(outDir)/07_stress_large_dark.png"
        )

        // 8. Permission Light (empty unauthorized state)
        let zeros35 = Array(repeating: 0, count: 35)
        let store8 = makeMockStore(counts35: zeros35, now: now, dailyGoal: 2000, hasPermission: false)
        try renderPopover(
            view: PopoverView(store: store8, onRequestAccessibility: {}, onQuit: {}),
            isDark: false,
            to: "\(outDir)/08_permission_light.png"
        )

        // 9. Shareable Daily Card PNG ("今日码字战报")
        let store9 = makeMockStore(counts35: rich35, now: now, dailyGoal: 2000, accentTheme: .indigo, extraApps: true)
        if let cardPNG = ShareCardRenderer.renderPNGData(store: store9) {
            try cardPNG.write(to: URL(fileURLWithPath: "\(outDir)/09_share_card.png"))
            print("Rendered Share Card: 09_share_card.png (\(cardPNG.count) bytes)")
        } else {
            throw NSError(domain: "PreviewRender", code: 3)
        }

        print("Rendered all v2.0 previews to \(outDir)")
    }
}

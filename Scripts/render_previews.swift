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

/// Renders a SwiftUI view inside a macOS 26 Liquid Glass panel over a colorful desktop wallpaper
/// so screenshots faithfully show true optical Liquid Glass translucency & legibility.
@MainActor
func renderLiquidGlassPopover(
    view: PopoverView,
    isDark: Bool,
    to outputPath: String
) throws {
    let appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)!
    NSApp.appearance = appearance
    let hosted = NSHostingView(rootView: view.environment(\.colorScheme, isDark ? .dark : .light))
    hosted.appearance = appearance

    let fitting = hosted.fittingSize
    print("Preview \(URL(fileURLWithPath: outputPath).lastPathComponent): fittingSize = \(fitting.width) x \(fitting.height)")
    assert(abs(fitting.width - 332.0) < 1.0, "Expected width 332, got \(fitting.width)")

    let padding: CGFloat = 24
    let totalSize = NSSize(width: fitting.width + padding * 2, height: fitting.height + padding * 2)

    // Colorful macOS Tahoe-inspired wallpaper backdrop so Liquid Glass refraction shines through
    let wallpaperView = NSHostingView(
        rootView: ZStack {
            if isDark {
                LinearGradient(
                    colors: [
                        Color(red: 0.08, green: 0.14, blue: 0.24),
                        Color(red: 0.13, green: 0.10, blue: 0.22),
                        Color(red: 0.07, green: 0.18, blue: 0.18)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(Color(red: 0.25, green: 0.65, blue: 0.55).opacity(0.32))
                    .frame(width: 240, height: 240)
                    .blur(radius: 50)
                    .offset(x: -70, y: -120)
                Circle()
                    .fill(Color(red: 0.90, green: 0.62, blue: 0.25).opacity(0.24))
                    .frame(width: 220, height: 220)
                    .blur(radius: 55)
                    .offset(x: 90, y: 110)
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.72, green: 0.87, blue: 0.96),
                        Color(red: 0.84, green: 0.92, blue: 0.85),
                        Color(red: 0.96, green: 0.88, blue: 0.78)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(Color(red: 0.48, green: 0.82, blue: 0.64).opacity(0.35))
                    .frame(width: 240, height: 240)
                    .blur(radius: 45)
                    .offset(x: -80, y: -110)
                Circle()
                    .fill(Color(red: 0.98, green: 0.78, blue: 0.44).opacity(0.35))
                    .frame(width: 220, height: 220)
                    .blur(radius: 50)
                    .offset(x: 85, y: 120)
            }
        }
        .frame(width: totalSize.width, height: totalSize.height)
    )
    wallpaperView.frame = NSRect(origin: .zero, size: totalSize)

    let root = NSView(frame: NSRect(origin: .zero, size: totalSize))
    root.wantsLayer = true
    root.appearance = appearance
    root.addSubview(wallpaperView)

    let panelFrame = NSRect(x: padding, y: padding, width: fitting.width, height: fitting.height)
    hosted.frame = NSRect(origin: .zero, size: fitting)

    if #available(macOS 26.0, *) {
        let glassPanel = NSGlassEffectView(frame: panelFrame)
        glassPanel.cornerRadius = 22
        glassPanel.style = .regular
        glassPanel.appearance = appearance
        glassPanel.contentView = hosted
        root.addSubview(glassPanel)
    } else {
        let vfx = NSVisualEffectView(frame: panelFrame)
        vfx.material = .popover
        vfx.blendingMode = .withinWindow
        vfx.state = .active
        vfx.wantsLayer = true
        vfx.layer?.cornerRadius = 22
        vfx.layer?.masksToBounds = true
        vfx.addSubview(hosted)
        root.addSubview(vfx)
    }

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
    window.contentView = root
    window.layoutIfNeeded()
    root.layoutSubtreeIfNeeded()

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
    root.cacheDisplay(in: root.bounds, to: rep)

    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "PreviewRender", code: 2)
    }
    try pngData.write(to: URL(fileURLWithPath: outputPath))
}

@MainActor
func renderAll10FrogsSheet(to outputPath: String) throws {
    let appearance = NSAppearance(named: .darkAqua)!
    let columns = Array(repeating: GridItem(.fixed(136), spacing: 14), count: 3)
    let sheet = VStack(spacing: 16) {
        Text("奶家人 · 全 6 级 3D 进化图鉴")
            .font(.system(size: 16, weight: .bold, design: .rounded))
            .foregroundColor(.white)

        LazyVGrid(columns: columns, spacing: 14) {
            ForEach(FrogTier.allCases) { tier in
                VStack(spacing: 6) {
                    MilkFrogView(tier: tier, size: 88, isUnlocked: true)
                    Text("Lv.\(tier.rawValue) \(tier.name)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                    Text("\(tier.thresholdLabel) 字 · \(tier.quip)")
                        .font(.system(size: 10))
                        .foregroundColor(Color.white.opacity(0.62))
                        .lineLimit(1)
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 8)
                .frame(width: 136)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.white.opacity(0.07))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(tier.badgeColor.opacity(0.35), lineWidth: 0.8)
                        )
                )
            }
        }
    }
    .padding(24)
    .background(Color(red: 0.08, green: 0.10, blue: 0.11))
    .environment(\.colorScheme, .dark)

    let hosted = NSHostingView(rootView: sheet)
    hosted.appearance = appearance
    let fitting = hosted.fittingSize
    hosted.frame = NSRect(origin: .zero, size: fitting)

    let window = NSWindow(
        contentRect: NSRect(origin: .zero, size: fitting),
        styleMask: [.borderless],
        backing: .buffered,
        defer: false
    )
    window.isReleasedWhenClosed = false
    window.appearance = appearance
    window.contentView = hosted
    window.layoutIfNeeded()
    hosted.layoutSubtreeIfNeeded()

    defer {
        window.orderOut(nil)
        window.contentView = nil
    }

    let scale = 2
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(fitting.width) * scale,
        pixelsHigh: Int(fitting.height) * scale,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return }
    rep.size = fitting
    hosted.cacheDisplay(in: hosted.bounds, to: rep)
    if let png = rep.representation(using: .png, properties: [:]) {
        try png.write(to: URL(fileURLWithPath: outputPath))
    }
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

        let rich35: [Int] = [
            820, 1450, 2100, 0, 1680, 2400, 950,
            1900, 2250, 1100, 2600, 1780, 0, 620,
            2340, 1890, 2150, 1420, 2810, 1340, 0,
            1560, 2480, 1920, 740, 2100, 1650, 0,
            1120, 2340, 890, 1840, 1450, 1920, 2486
        ]

        // 0. All 10 Soft-Clay Milk Frogs close-up sheet
        try renderAll10FrogsSheet(to: "\(outDir)/00_all_10_frogs.png")

        // 1. Dashboard Light (736 words = 14 units -> 大奶蛙 + 奶鸡 + 奶粉!)
        var light35 = rich35
        light35[light35.count - 1] = 736
        let store1 = makeMockStore(counts35: light35, now: now, extraApps: true)
        try renderLiquidGlassPopover(
            view: PopoverView(store: store1, onRequestAccessibility: {}, onQuit: {}),
            isDark: false,
            to: "\(outDir)/01_dashboard_light.png"
        )

        // 2. Dashboard Dark (2,486 words = 49 units -> 奶神 + 奶天使 + 小奶蛙!)
        let store2 = makeMockStore(counts35: rich35, now: now, extraApps: true, liveWPM: 46)
        try renderLiquidGlassPopover(
            view: PopoverView(store: store2, onRequestAccessibility: {}, onQuit: {}, initialActiveFrogQuip: "奶神：奶神降临！"),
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

        // 6. Frog Dex (软陶奶蛙图鉴) Dark
        let store6 = makeMockStore(counts35: rich35, now: now)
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

        // 8. Heavy Stress Test (King Frog + 6-digit counts + long app name!)
        let huge35 = Array(repeating: 14000, count: 34) + [26840]
        let store8 = makeMockStore(counts35: huge35, now: now, largeStress: true, liveWPM: 82)
        try renderLiquidGlassPopover(
            view: PopoverView(store: store8, onRequestAccessibility: {}, onQuit: {}),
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
        if let cardPNG = ShareCardRenderer.renderPNGData(store: store10, scale: 4) {
            try cardPNG.write(to: URL(fileURLWithPath: "\(outDir)/10_share_card.png"))
            print("Rendered 4x UHD Share Card: \(cardPNG.count) bytes")
        }

        print("Rendered all 11 Liquid Glass & Milk Frog previews to \(outDir)")
    }
}

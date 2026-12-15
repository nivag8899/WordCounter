import AppKit
import SwiftUI
import Foundation

@MainActor
func makeMockStore(
    counts: [Int],
    now: Date,
    countMode: CountMode = .words,
    pinyinMode: PinyinMode = .quanpin,
    isPaused: Bool = false,
    hasPermission: Bool = true,
    largeAppsStressTest: Bool = false,
    extraApps: Bool = false
) -> StatsStore {
    let df = DateFormatter()
    df.calendar = Calendar(identifier: .gregorian)
    df.locale = Locale(identifier: "en_US_POSIX")
    df.timeZone = TimeZone.current
    df.dateFormat = "yyyy-MM-dd"

    let cal = Calendar(identifier: .gregorian)
    let today = cal.startOfDay(for: now)

    var days: [String: DayStats] = [:]
    // counts[0] = 6 days ago ... counts[6] = today
    for (idx, total) in counts.enumerated() {
        let offset = (counts.count - 1) - idx
        if let date = cal.date(byAdding: .day, value: -offset, to: today) {
            let key = df.string(from: date)
            let cjk = Int(Double(total) * 0.78)
            let engWords = total - cjk
            let engChars = engWords * 5
            let other = max(0, total / 15)
            let keys = Int(Double(total) * 2.65)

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
                apps: apps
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
    store.isPaused = isPaused
    store.hasAccessibilityPermission = hasPermission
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
    backdrop.layer?.cornerRadius = 14
    backdrop.layer?.masksToBounds = true
    backdrop.layer?.backgroundColor = (isDark
        ? NSColor(calibratedRed: 0.125, green: 0.130, blue: 0.155, alpha: 1.0)
        : NSColor(calibratedRed: 0.945, green: 0.950, blue: 0.968, alpha: 1.0)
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
    assert(abs(fitting.width - 328.0) < 1.0, "Expected width 328, got \(fitting.width)")

    let padding: CGFloat = 16
    let totalSize = NSSize(width: fitting.width + padding * 2, height: fitting.height + padding * 2)

    container.frame = NSRect(origin: .zero, size: totalSize)
    container.layer?.backgroundColor = (isDark
        ? NSColor(calibratedRed: 0.08, green: 0.085, blue: 0.10, alpha: 1.0)
        : NSColor(calibratedRed: 0.86, green: 0.88, blue: 0.92, alpha: 1.0)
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
    window.appearance = appearance
    window.isOpaque = false
    window.backgroundColor = .clear
    window.contentView = container
    window.layoutIfNeeded()
    container.layoutSubtreeIfNeeded()

    let scale = 2
    let pxWidth = Int(totalSize.width) * scale
    let pxHeight = Int(totalSize.height) * scale

    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pxWidth,
        pixelsHigh: pxHeight,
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
    window.close()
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

        // 1. Normal Light (with extra apps collapsed)
        let store1 = makeMockStore(counts: [1120, 2340, 890, 1840, 1450, 1920, 2486], now: now, extraApps: true)
        try renderPopover(
            view: PopoverView(store: store1, onRequestAccessibility: {}, onQuit: {}),
            isDark: false,
            to: "\(outDir)/01_normal_light.png"
        )

        // 2. Normal Dark (with 7-day app breakdown & expanded view)
        let store2 = makeMockStore(counts: [1120, 2340, 890, 1840, 1450, 1920, 2486], now: now, extraApps: true)
        try renderPopover(
            view: PopoverView(store: store2, onRequestAccessibility: {}, onQuit: {}, initialAppScope: .week, initialShowAllApps: true),
            isDark: true,
            to: "\(outDir)/02_normal_dark.png"
        )

        // 3. Permission Light
        let store3 = makeMockStore(counts: [0, 0, 0, 0, 0, 0, 0], now: now, hasPermission: false)
        try renderPopover(
            view: PopoverView(store: store3, onRequestAccessibility: {}, onQuit: {}),
            isDark: false,
            to: "\(outDir)/03_permission_light.png"
        )

        // 4. Large Numbers + Long App Name Stress Test Dark
        let store4 = makeMockStore(
            counts: [42100, 98300, 152000, 64800, 88200, 110400, 128450],
            now: now,
            countMode: .characters,
            largeAppsStressTest: true
        )
        try renderPopover(
            view: PopoverView(store: store4, onRequestAccessibility: {}, onQuit: {}),
            isDark: true,
            to: "\(outDir)/04_large_numbers_dark.png"
        )

        // 5. Paused Empty Light
        let store5 = makeMockStore(counts: [0, 0, 0, 0, 0, 0, 0], now: now, isPaused: true)
        try renderPopover(
            view: PopoverView(store: store5, onRequestAccessibility: {}, onQuit: {}),
            isDark: false,
            to: "\(outDir)/05_paused_empty_light.png"
        )

        // 6. Reset confirmation & hovered day Dark
        let store6 = makeMockStore(counts: [1120, 2340, 890, 1840, 1450, 1920, 2486], now: now)
        try renderPopover(
            view: PopoverView(
                store: store6,
                onRequestAccessibility: {},
                onQuit: {},
                initialShowResetConfirmation: true,
                initialHoveredDayKey: threeDaysAgoKey
            ),
            isDark: true,
            to: "\(outDir)/06_reset_hover_dark.png"
        )

        print("Rendered 6 previews to \(outDir)")
    }
}

import SwiftUI
import AppKit

struct ShareCardView: View {
    @ObservedObject var store: StatsStore

    private var theme: AccentTheme { store.accentTheme }
    private var primaryColor: Color { theme.primaryColor(isDark: true) }
    private var secondaryColor: Color { theme.secondaryColor(isDark: true) }
    private var goalProgress: Double { store.dailyGoalProgress }
    private var goalMet: Bool { store.isGoalAchieved }
    private var topApps: [AppRankItem] { Array(store.todayAppBreakdown().prefix(3)) }
    private var hourly: [Int] { store.todayHourlyCounts() }
    private var peakHour: (hour: Int, count: Int)? { store.todayPeakHour() }

    var body: some View {
        ZStack {
            // Deep rich slate background with dual ambient radial glows
            LinearGradient(
                colors: [
                    Color(red: 0.085, green: 0.092, blue: 0.130),
                    Color(red: 0.055, green: 0.060, blue: 0.088)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [
                    (goalMet ? Color(red: 0.16, green: 0.84, blue: 0.56) : primaryColor).opacity(0.28),
                    Color.clear
                ],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 230
            )

            RadialGradient(
                colors: [
                    secondaryColor.opacity(0.18),
                    Color.clear
                ],
                center: .bottomLeading,
                startRadius: 10,
                endRadius: 200
            )

            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack(alignment: .center, spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(theme.gradient(isDark: true))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.25), lineWidth: 0.75)
                            )
                        Text("字")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                    }
                    .frame(width: 28, height: 28)

                    VStack(alignment: .leading, spacing: 1) {
                        Text("每日码字战报")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white)
                        Text(store.todayDisplayDateString)
                            .font(.system(size: 11))
                            .foregroundColor(Color.white.opacity(0.58))
                    }

                    Spacer()

                    if store.currentStreakDays >= 2 {
                        HStack(spacing: 4) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 10.5))
                            Text("连续 \(store.currentStreakDays) 天")
                                .font(.system(size: 11, weight: .semibold))
                                .monospacedDigit()
                        }
                        .foregroundColor(Color(red: 1.0, green: 0.68, blue: 0.30))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color(red: 1.0, green: 0.58, blue: 0.20).opacity(0.18))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(Color(red: 1.0, green: 0.68, blue: 0.30).opacity(0.34), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }

                // Hero Metric + Goal Ring
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Text("今日输入")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(Color.white.opacity(0.6))

                            if goalMet {
                                Text("目标已达成")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(Color(red: 0.25, green: 0.90, blue: 0.62))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule()
                                            .fill(Color(red: 0.16, green: 0.84, blue: 0.56).opacity(0.18))
                                    )
                            }
                        }

                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(Self.formatNumber(store.todayPrimaryCount))
                                .font(.system(size: 46, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)

                            Text(store.countMode.unitLabel)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(Color.white.opacity(0.62))
                        }

                        if let peak = peakHour {
                            Text("巅峰时段 \(String(format: "%02d:00", peak.hour))–\(String(format: "%02d:00", (peak.hour + 1) % 24)) · \(Self.formatNumber(peak.count)) \(store.countMode.unitLabel)")
                                .font(.system(size: 11))
                                .foregroundColor(Color.white.opacity(0.55))
                                .monospacedDigit()
                                .lineLimit(1)
                        } else {
                            Text("每日目标 \(Self.formatNumber(store.dailyGoal)) \(store.countMode.unitLabel)")
                                .font(.system(size: 11))
                                .foregroundColor(Color.white.opacity(0.55))
                                .monospacedDigit()
                        }
                    }

                    Spacer(minLength: 4)

                    // Goal Ring
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.10), lineWidth: 8)

                        Circle()
                            .trim(from: 0, to: CGFloat(min(1.0, max(0.0, goalProgress))))
                            .stroke(
                                theme.ringGradient(isDark: true, goalAchieved: goalMet),
                                style: StrokeStyle(lineWidth: 8, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .shadow(
                                color: (goalMet ? Color(red: 0.16, green: 0.84, blue: 0.56) : primaryColor).opacity(0.45),
                                radius: 6,
                                x: 0,
                                y: 0
                            )

                        VStack(spacing: 1) {
                            if goalMet {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(Color(red: 0.25, green: 0.90, blue: 0.62))
                            }
                            Text("\(Int((goalProgress * 100).rounded()))%")
                                .font(.system(size: goalMet ? 13 : 15, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .monospacedDigit()
                        }
                    }
                    .frame(width: 74, height: 74)
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.white.opacity(0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.11), lineWidth: 0.75)
                        )
                )

                // 3 Metrics Strip
                HStack(spacing: 0) {
                    cardMetric(color: primaryColor, title: "中文汉字", value: "\(Self.formatNumber(store.todayStats.cjkChars)) 字")
                    Rectangle().fill(Color.white.opacity(0.09)).frame(width: 1, height: 26)
                    cardMetric(color: Color(red: 0.18, green: 0.78, blue: 0.72), title: "英文单词", value: "\(Self.formatNumber(store.todayStats.englishWords)) 词")
                    Rectangle().fill(Color.white.opacity(0.09)).frame(width: 1, height: 26)
                    cardMetric(color: secondaryColor, title: "总击键数", value: "\(Self.formatNumber(store.todayStats.keystrokes)) 次")
                }
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.05))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.09), lineWidth: 0.75)
                        )
                )

                // Top 3 Apps
                if !topApps.isEmpty {
                    let maxCount = max(topApps.first?.count ?? 1, 1)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("高频输入应用")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(Color.white.opacity(0.72))

                        ForEach(Array(topApps.enumerated()), id: \.element.id) { index, item in
                            let ratio = max(0.04, min(1.0, Double(item.count) / Double(maxCount)))
                            HStack(spacing: 10) {
                                if let nsImg = AppIconCache.icon(forBundleID: item.bundleID) {
                                    Image(nsImage: nsImg)
                                        .resizable()
                                        .interpolation(.high)
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 20, height: 20)
                                        .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                                } else {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                            .fill(primaryColor.opacity(0.24))
                                        Text(item.name.first.map { String($0).uppercased() } ?? "A")
                                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                            .foregroundColor(.white)
                                    }
                                    .frame(width: 20, height: 20)
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(item.name)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(.white)
                                            .lineLimit(1)
                                            .truncationMode(.tail)
                                        Spacer(minLength: 4)
                                        Text("\(Self.formatNumber(item.count)) \(store.countMode.unitLabel)")
                                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                            .foregroundColor(.white)
                                            .monospacedDigit()
                                        Text("\(Int((item.share * 100).rounded()))%")
                                            .font(.system(size: 10.5))
                                            .foregroundColor(Color.white.opacity(0.55))
                                            .monospacedDigit()
                                            .frame(width: 32, alignment: .trailing)
                                    }

                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            Capsule().fill(Color.white.opacity(0.09))
                                            Capsule()
                                                .fill(theme.appRankFill(rank: index, isDark: true))
                                                .frame(width: max(4, geo.size.width * ratio))
                                        }
                                    }
                                    .frame(height: 4.5)
                                }
                            }
                        }
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white.opacity(0.05))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.09), lineWidth: 0.75)
                            )
                    )
                }

                // 24h Flow Sparkline
                let maxHour = max(hourly.max() ?? 0, 1)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("24 小时输入节律")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(Color.white.opacity(0.72))
                        Spacer()
                        Text("活跃 \(store.todayActiveHoursCount()) 小时")
                            .font(.system(size: 10.5))
                            .foregroundColor(Color.white.opacity(0.5))
                            .monospacedDigit()
                    }

                    HStack(alignment: .bottom, spacing: 3.5) {
                        ForEach(0..<24, id: \.self) { hour in
                            let val = hourly[hour]
                            let ratio = CGFloat(val) / CGFloat(maxHour)
                            let isPeak = peakHour?.hour == hour && val > 0
                            let h = val > 0 ? max(5, ratio * 34) : 2.5
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(
                                    isPeak
                                        ? AnyShapeStyle(theme.verticalBarGradient(isDark: true))
                                        : AnyShapeStyle(val > 0 ? primaryColor.opacity(0.52) : Color.white.opacity(0.10))
                                )
                                .frame(maxWidth: .infinity)
                                .frame(height: h)
                        }
                    }
                    .frame(height: 36, alignment: .bottom)

                    HStack {
                        Text("00:00")
                        Spacer()
                        Text("06:00")
                        Spacer()
                        Text("12:00")
                        Spacer()
                        Text("18:00")
                        Spacer()
                        Text("23:00")
                    }
                    .font(.system(size: 9.5))
                    .foregroundColor(Color.white.opacity(0.4))
                    .monospacedDigit()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.05))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.09), lineWidth: 0.75)
                        )
                )

                // Footer watermark
                HStack {
                    HStack(spacing: 4) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 10))
                        Text("纯本地统计 · 专注每一字")
                            .font(.system(size: 10.5))
                    }
                    .foregroundColor(Color.white.opacity(0.42))

                    Spacer()

                    Text("WordCounter for macOS")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundColor(Color.white.opacity(0.45))
                }
                .padding(.horizontal, 2)
            }
            .padding(20)
        }
        .frame(width: 380)
        .fixedSize(horizontal: true, vertical: true)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
    }

    private func cardMetric(color: Color, title: String, value: String) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 4) {
                Circle().fill(color).frame(width: 5, height: 5)
                Text(title)
                    .font(.system(size: 10.5))
                    .foregroundColor(Color.white.opacity(0.58))
            }
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 4)
    }

    private static func formatNumber(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}

@MainActor
enum ShareCardRenderer {
    static func renderPNGData(store: StatsStore) -> Data? {
        let appearance = NSAppearance(named: .darkAqua)!
        let view = ShareCardView(store: store).environment(\.colorScheme, .dark)
        let hosted = NSHostingView(rootView: view)
        hosted.appearance = appearance
        let fitting = hosted.fittingSize
        guard fitting.width > 0, fitting.height > 0 else { return nil }

        let container = NSView(frame: NSRect(origin: .zero, size: fitting))
        container.wantsLayer = true
        container.appearance = appearance
        hosted.frame = NSRect(origin: .zero, size: fitting)
        container.addSubview(hosted)

        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: fitting),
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
            pixelsWide: Int(fitting.width) * scale,
            pixelsHigh: Int(fitting.height) * scale,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return nil
        }
        rep.size = fitting
        container.cacheDisplay(in: container.bounds, to: rep)

        return rep.representation(using: .png, properties: [:])
    }

    @discardableResult
    static func copyToClipboard(store: StatsStore) -> Bool {
        guard let pngData = renderPNGData(store: store) else { return false }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setData(pngData, forType: .png)
        if let nsImage = NSImage(data: pngData), let tiff = nsImage.tiffRepresentation {
            pasteboard.setData(tiff, forType: .tiff)
        }
        return true
    }
}

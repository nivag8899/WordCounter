import SwiftUI
import AppKit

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

enum AppScope: String, CaseIterable, Identifiable {
    case today
    case week

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .today: return "今日"
        case .week: return "7天"
        }
    }
}

struct PopoverView: View {
    @ObservedObject var store: StatsStore
    let onRequestAccessibility: () -> Void
    let onQuit: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var showResetConfirmation: Bool
    @State private var hoveredDayKey: String?
    @State private var appScope: AppScope
    @State private var showAllApps: Bool

    init(
        store: StatsStore,
        onRequestAccessibility: @escaping () -> Void,
        onQuit: @escaping () -> Void,
        initialShowResetConfirmation: Bool = false,
        initialHoveredDayKey: String? = nil,
        initialAppScope: AppScope = .today,
        initialShowAllApps: Bool = false
    ) {
        self.store = store
        self.onRequestAccessibility = onRequestAccessibility
        self.onQuit = onQuit
        _showResetConfirmation = State(initialValue: initialShowResetConfirmation)
        _hoveredDayKey = State(initialValue: initialHoveredDayKey)
        _appScope = State(initialValue: initialAppScope)
        _showAllApps = State(initialValue: initialShowAllApps)
    }

    // MARK: - Design Tokens

    private var isDark: Bool { colorScheme == .dark }

    private var cardFill: Color {
        isDark ? Color.white.opacity(0.065) : Color.white.opacity(0.76)
    }

    private var cardStroke: Color {
        isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.07)
    }

    private var hairlineDivider: Color {
        isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.065)
    }

    private var mutedBarFill: Color {
        isDark ? Color.white.opacity(0.18) : Color.black.opacity(0.12)
    }

    private var accentColorSolid: Color {
        Color(red: 0.36, green: 0.44, blue: 0.96)
    }

    private var accentGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.34, green: 0.44, blue: 0.98),
                Color(red: 0.47, green: 0.35, blue: 0.95)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var recentItems: [DayChartItem] {
        store.recentDays(count: 7)
    }

    private var sevenDayTotal: Int {
        recentItems.reduce(0) { $0 + $1.count }
    }

    private var sevenDayAverage: Int {
        guard !recentItems.isEmpty else { return 0 }
        return sevenDayTotal / recentItems.count
    }

    private var appItems: [AppRankItem] {
        switch appScope {
        case .today:
            return store.todayAppBreakdown()
        case .week:
            return store.recentDaysAppBreakdown(count: 7)
        }
    }

    var body: some View {
        let currentApps = appItems
        VStack(alignment: .leading, spacing: 11) {
            headerSection

            if !store.hasAccessibilityPermission {
                permissionBanner
            }

            heroCard

            if store.hasAccessibilityPermission || !currentApps.isEmpty {
                appBreakdownSection(items: currentApps)
            }

            historyChartSection

            settingsCard

            footerSection
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .frame(width: 328)
        .fixedSize(horizontal: true, vertical: true)
    }

    // MARK: - Header

    private var statusDotColor: Color {
        if !store.hasAccessibilityPermission {
            return Color.orange
        }
        return store.isPaused ? Color.orange : Color(red: 0.18, green: 0.78, blue: 0.45)
    }

    private var headerSection: some View {
        HStack(alignment: .center, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(accentGradient)
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.75)
                    )
                Text("字")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }
            .frame(width: 26, height: 26)
            .shadow(color: accentColorSolid.opacity(isDark ? 0.35 : 0.22), radius: 3, x: 0, y: 1.5)

            VStack(alignment: .leading, spacing: 2) {
                Text("每日字数统计")
                    .font(.system(size: 13.5, weight: .semibold))
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Circle()
                        .fill(statusDotColor)
                        .frame(width: 6, height: 6)

                    Text(store.todayDisplayDateString)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            Button {
                store.isPaused.toggle()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: store.isPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 9.5, weight: .semibold))
                    Text(store.isPaused ? "继续" : "暂停")
                        .font(.system(size: 11, weight: .medium))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(store.isPaused
                              ? Color.orange.opacity(isDark ? 0.22 : 0.14)
                              : (isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.055)))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(
                            store.isPaused
                            ? Color.orange.opacity(0.45)
                            : cardStroke,
                            lineWidth: 1
                        )
                )
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .foregroundColor(store.isPaused ? .orange : .primary)
            }
            .buttonStyle(.plain)
            .help(store.isPaused ? "恢复统计" : "暂停统计")
        }
    }

    // MARK: - Permission Banner

    private var permissionBanner: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "hand.raised.fill")
                    .foregroundColor(.orange)
                    .font(.system(size: 13))
                    .padding(.top, 1.5)

                VStack(alignment: .leading, spacing: 2) {
                    Text("需要开启辅助功能权限")
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                    Text("用于跨应用统计每日输入字数，不会记录或上传任何具体文本内容。")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button {
                onRequestAccessibility()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "lock.open.fill")
                        .font(.system(size: 10.5, weight: .semibold))
                    Text("前往开启权限")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6.5)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.96, green: 0.56, blue: 0.14),
                                    Color(red: 0.90, green: 0.43, blue: 0.08)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .shadow(color: Color.orange.opacity(isDark ? 0.25 : 0.22), radius: 2, x: 0, y: 1)
            }
            .buttonStyle(.plain)
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.orange.opacity(isDark ? 0.14 : 0.10))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(Color.orange.opacity(isDark ? 0.32 : 0.28), lineWidth: 0.75)
                )
        )
    }

    // MARK: - Hero Card

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                Text("今日输入")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)

                Spacer()

                if store.isPaused {
                    Text("已暂停")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.orange)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.orange.opacity(isDark ? 0.20 : 0.14))
                        )
                        .lineLimit(1)
                } else if let pct = store.deltaVsYesterdayPercent {
                    deltaBadge(percent: pct)
                } else {
                    Text(store.countMode.descriptionText)
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary.opacity(0.85))
                        .lineLimit(1)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Self.formatNumber(store.todayPrimaryCount))
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                Text(store.countMode.unitLabel)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 0)
            }

            Rectangle()
                .fill(hairlineDivider)
                .frame(height: 1)

            HStack(spacing: 0) {
                metricCell(
                    dotColor: accentColorSolid,
                    title: "中文",
                    value: "\(Self.formatNumber(store.todayStats.cjkChars)) 字"
                )
                Rectangle()
                    .fill(hairlineDivider)
                    .frame(width: 1, height: 24)
                metricCell(
                    dotColor: Color(red: 0.14, green: 0.70, blue: 0.67),
                    title: "英文",
                    value: "\(Self.formatNumber(store.todayStats.englishWords)) 词"
                )
                Rectangle()
                    .fill(hairlineDivider)
                    .frame(width: 1, height: 24)
                metricCell(
                    dotColor: Color(red: 0.58, green: 0.44, blue: 0.94),
                    title: "击键",
                    value: "\(Self.formatNumber(store.todayStats.keystrokes)) 次"
                )
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(cardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(cardStroke, lineWidth: 0.75)
                )
        )
    }

    @ViewBuilder
    private func deltaBadge(percent: Int) -> some View {
        let isPositive = percent >= 0
        let sign = percent > 0 ? "+" : ""
        let text = "较昨日 \(sign)\(percent)%"
        let badgeColor: Color = isPositive
            ? Color(red: 0.13, green: 0.72, blue: 0.43)
            : Color.secondary

        Text(text)
            .font(.system(size: 10.5, weight: .medium))
            .monospacedDigit()
            .foregroundColor(badgeColor)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(
                Capsule(style: .continuous)
                    .fill(badgeColor.opacity(isDark ? 0.18 : 0.12))
            )
            .lineLimit(1)
    }

    private func metricCell(dotColor: Color, title: String, value: String) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 4) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 5, height: 5)
                Text(title)
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Text(value)
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 4)
    }

    // MARK: - Per-App Breakdown Section

    private func appBreakdownSection(items: [AppRankItem]) -> some View {
        let visibleItems = showAllApps ? Array(items.prefix(8)) : Array(items.prefix(4))
        let maxAppCount = max(items.first?.count ?? 0, 1)

        return VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .center) {
                Text("应用统计")
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)

                Spacer(minLength: 8)

                segmentedPill(
                    options: AppScope.allCases,
                    selection: $appScope,
                    titleFor: { $0.displayName },
                    width: 84,
                    height: 20,
                    fontSize: 10
                )
            }
            .padding(.horizontal, 2)

            VStack(spacing: 8) {
                if items.isEmpty {
                    HStack {
                        Spacer(minLength: 0)
                        Text("开始输入后将自动统计各应用字数")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 10)
                } else {
                    ForEach(Array(visibleItems.enumerated()), id: \.element.id) { index, item in
                        appRow(item: item, rank: index, maxCount: maxAppCount)
                    }

                    if items.count > 4 {
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) {
                                showAllApps.toggle()
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(showAllApps ? "收起" : "展开其余 \(items.count - 4) 个应用")
                                    .font(.system(size: 10.5, weight: .medium))
                                Image(systemName: showAllApps ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 9, weight: .semibold))
                            }
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(cardFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(cardStroke, lineWidth: 0.75)
                    )
            )
        }
    }

    private func appRow(item: AppRankItem, rank: Int, maxCount: Int) -> some View {
        let ratio = max(0.03, min(1.0, Double(item.count) / Double(max(1, maxCount))))
        let percentText = "\(Int((item.share * 100).rounded()))%"

        return HStack(alignment: .center, spacing: 8) {
            appIconView(bundleID: item.bundleID, name: item.name, rank: rank)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(item.name)
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.tail)

                    Spacer(minLength: 4)

                    Text("\(Self.formatNumber(item.count)) \(store.countMode.unitLabel)")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text(percentText)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .frame(width: 30, alignment: .trailing)
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous)
                            .fill(isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.065))

                        Capsule(style: .continuous)
                            .fill(appBarStyle(rank: rank))
                            .frame(width: max(4, geo.size.width * ratio))
                    }
                }
                .frame(height: 4)
            }
        }
    }

    @ViewBuilder
    private func appIconView(bundleID: String, name: String, rank: Int) -> some View {
        if let nsImage = AppIconCache.icon(forBundleID: bundleID) {
            Image(nsImage: nsImage)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: 18, height: 18)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        } else {
            let initial = name.first.map { String($0).uppercased() } ?? "A"
            ZStack {
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .fill(appBadgeColor(rank: rank).opacity(isDark ? 0.25 : 0.16))
                Text(initial)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(appBadgeColor(rank: rank))
            }
            .frame(width: 18, height: 18)
        }
    }

    private func appBadgeColor(rank: Int) -> Color {
        switch rank {
        case 0: return accentColorSolid
        case 1: return Color(red: 0.14, green: 0.70, blue: 0.67)
        case 2: return Color(red: 0.58, green: 0.44, blue: 0.94)
        default: return Color.secondary
        }
    }

    private func appBarStyle(rank: Int) -> AnyShapeStyle {
        switch rank {
        case 0:
            return AnyShapeStyle(accentGradient)
        case 1:
            return AnyShapeStyle(Color(red: 0.14, green: 0.70, blue: 0.67).opacity(0.85))
        case 2:
            return AnyShapeStyle(Color(red: 0.58, green: 0.44, blue: 0.94).opacity(0.80))
        default:
            return AnyShapeStyle(isDark ? Color.white.opacity(0.32) : Color.black.opacity(0.24))
        }
    }

    // MARK: - 7-Day History Chart

    private var historyChartSection: some View {
        let items = recentItems
        let maxCount = max(items.map(\.count).max() ?? 0, 1)
        let barAreaHeight: CGFloat = 58
        let avgRatio = CGFloat(sevenDayAverage) / CGFloat(maxCount)

        return VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .center) {
                Text("近 7 天")
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)

                Spacer(minLength: 8)

                if let hoveredKey = hoveredDayKey,
                   let hoveredItem = items.first(where: { $0.dateKey == hoveredKey }) {
                    Text("\(hoveredItem.fullDateLabel) · \(Self.formatNumber(hoveredItem.count)) \(store.countMode.unitLabel)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(accentColorSolid)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                } else {
                    Text("合计 \(Self.formatNumber(sevenDayTotal)) · 日均 \(Self.formatNumber(sevenDayAverage))")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(.horizontal, 2)

            ZStack(alignment: .bottom) {
                if sevenDayAverage == 0 {
                    VStack {
                        Spacer()
                        Text("开始输入后将显示近 7 天趋势")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary.opacity(0.75))
                            .padding(.bottom, 26)
                        Spacer()
                    }
                    .frame(height: 100)
                    .allowsHitTesting(false)
                } else {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        Path { path in
                            path.move(to: CGPoint(x: 0, y: 0.5))
                            path.addLine(to: CGPoint(x: 278, y: 0.5))
                        }
                        .stroke(
                            isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.12),
                            style: StrokeStyle(lineWidth: 1, dash: [3, 3])
                        )
                        .frame(height: 1)
                        .padding(.bottom, max(2, min(barAreaHeight - 2, avgRatio * barAreaHeight)) + 24)
                    }
                    .frame(height: 100)
                    .allowsHitTesting(false)
                }

                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(items) { item in
                        let ratio = CGFloat(item.count) / CGFloat(maxCount)
                        let barHeight = item.count > 0 ? max(6, ratio * barAreaHeight) : 3
                        let isHovered = hoveredDayKey == item.dateKey

                        VStack(spacing: 0) {
                            Text(item.count > 0 ? Self.compactCount(item.count) : "")
                                .font(.system(size: 9.5, weight: (item.isToday || isHovered) ? .semibold : .regular))
                                .foregroundColor((item.isToday || isHovered) ? accentColorSolid : .secondary)
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .frame(height: 14)

                            Spacer(minLength: 4).frame(height: 4)

                            ZStack(alignment: .bottom) {
                                Color.clear
                                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                    .fill(barShapeStyle(isToday: item.isToday, isHovered: isHovered))
                                    .frame(height: barHeight)
                            }
                            .frame(height: barAreaHeight)

                            Spacer(minLength: 6).frame(height: 6)

                            Group {
                                if item.isToday {
                                    Text(item.label)
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1.5)
                                        .background(
                                            Capsule(style: .continuous)
                                                .fill(accentColorSolid)
                                        )
                                } else {
                                    Text(item.label)
                                        .font(.system(size: 10.5, weight: isHovered ? .semibold : .regular))
                                        .foregroundColor(isHovered ? .primary : .secondary)
                                }
                            }
                            .frame(height: 18)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                        .onHover { inside in
                            if inside {
                                hoveredDayKey = item.dateKey
                            } else if hoveredDayKey == item.dateKey {
                                hoveredDayKey = nil
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(cardFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(cardStroke, lineWidth: 0.75)
                    )
            )
        }
    }

    private func barShapeStyle(isToday: Bool, isHovered: Bool) -> AnyShapeStyle {
        if isToday {
            return AnyShapeStyle(accentGradient)
        }
        if isHovered {
            return AnyShapeStyle(accentColorSolid.opacity(0.68))
        }
        return AnyShapeStyle(mutedBarFill)
    }

    // MARK: - Grouped Settings Card

    private var settingsCard: some View {
        VStack(spacing: 0) {
            HStack {
                Text("统计口径")
                    .font(.system(size: 12))
                    .lineLimit(1)
                Spacer()
                segmentedPill(
                    options: CountMode.allCases,
                    selection: $store.countMode,
                    titleFor: { $0.displayName },
                    width: 124,
                    height: 24,
                    fontSize: 11
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .help(store.countMode.descriptionText)

            Rectangle()
                .fill(hairlineDivider)
                .frame(height: 1)
                .padding(.leading, 12)

            HStack {
                Text("拼音估算")
                    .font(.system(size: 12))
                    .lineLimit(1)
                Spacer()
                segmentedPill(
                    options: PinyinMode.allCases,
                    selection: $store.pinyinMode,
                    titleFor: { $0.displayName },
                    width: 124,
                    height: 24,
                    fontSize: 11
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .help("当部分终端或网页应用无法读取已提交文本时，按全拼或双拼估算中文输入字数")

            Rectangle()
                .fill(hairlineDivider)
                .frame(height: 1)
                .padding(.leading, 12)

            HStack {
                Text("开机自动启动")
                    .font(.system(size: 12))
                    .lineLimit(1)
                Spacer()
                Toggle("", isOn: Binding(
                    get: { store.launchAtLogin },
                    set: { store.toggleLaunchAtLogin($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(cardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(cardStroke, lineWidth: 0.75)
                )
        )
    }

    private func segmentedPill<T: Hashable & Identifiable>(
        options: [T],
        selection: Binding<T>,
        titleFor: @escaping (T) -> String,
        width: CGFloat,
        height: CGFloat,
        fontSize: CGFloat
    ) -> some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = selection.wrappedValue == option
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selection.wrappedValue = option
                    }
                } label: {
                    Text(titleFor(option))
                        .font(.system(size: fontSize, weight: isSelected ? .semibold : .regular))
                        .foregroundColor(isSelected ? .primary : .secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(
                            Group {
                                if isSelected {
                                    RoundedRectangle(cornerRadius: max(4, height * 0.25), style: .continuous)
                                        .fill(isDark ? Color.white.opacity(0.16) : Color.white)
                                        .shadow(
                                            color: Color.black.opacity(isDark ? 0.25 : 0.08),
                                            radius: 1.5,
                                            x: 0,
                                            y: 0.5
                                        )
                                }
                            }
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .frame(width: width, height: height)
        .background(
            RoundedRectangle(cornerRadius: max(5, height * 0.31), style: .continuous)
                .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.055))
        )
    }

    // MARK: - Footer

    private var footerSection: some View {
        HStack(spacing: 6) {
            if showResetConfirmation {
                Text("确认清零今日？")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .lineLimit(1)

                Button {
                    store.resetToday()
                    showResetConfirmation = false
                } label: {
                    Text("清零")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(Color(red: 0.90, green: 0.28, blue: 0.28))
                        )
                }
                .buttonStyle(.plain)

                Button {
                    showResetConfirmation = false
                } label: {
                    Text("取消")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.055))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .strokeBorder(cardStroke, lineWidth: 0.75)
                        )
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    showResetConfirmation = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 10))
                        Text("清零今日")
                            .font(.system(size: 11))
                    }
                    .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 8)

            Button {
                onQuit()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "power")
                        .font(.system(size: 10))
                    Text("退出")
                        .font(.system(size: 11))
                }
                .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
            .lineLimit(1)
        }
        .padding(.horizontal, 2)
        .padding(.top, 2)
    }

    // MARK: - Formatting

    private static func formatNumber(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private static func compactCount(_ value: Int) -> String {
        if value >= 10_000 {
            return String(format: "%.1fw", Double(value) / 10_000.0)
        }
        if value >= 1_000 {
            return String(format: "%.1fk", Double(value) / 1_000.0)
        }
        return "\(value)"
    }
}

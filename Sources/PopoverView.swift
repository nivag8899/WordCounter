import SwiftUI
import AppKit

enum InsightsTab: String, CaseIterable, Identifiable {
    case apps
    case trend
    case hourly

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .apps: return "应用"
        case .trend: return "趋势"
        case .hourly: return "时段"
        }
    }
}

enum TrendSubMode: String, CaseIterable, Identifiable {
    case sevenDays
    case heatmap

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .sevenDays: return "7天"
        case .heatmap: return "热力"
        }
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
    let onShareCard: () -> Bool
    let onExportCSV: () -> Void
    let onQuit: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var insightsTab: InsightsTab
    @State private var trendSubMode: TrendSubMode
    @State private var appScope: AppScope
    @State private var showAllApps: Bool
    @State private var showSettings: Bool
    @State private var showResetConfirmation: Bool
    @State private var hoveredDayKey: String?
    @State private var hoveredHeatmapKey: String?
    @State private var hoveredHour: Int?
    @State private var hoveredAppID: String?
    @State private var toastMessage: String?

    init(
        store: StatsStore,
        onRequestAccessibility: @escaping () -> Void,
        onShareCard: @escaping () -> Bool = { false },
        onExportCSV: @escaping () -> Void = {},
        onQuit: @escaping () -> Void,
        initialInsightsTab: InsightsTab = .apps,
        initialTrendSubMode: TrendSubMode = .sevenDays,
        initialAppScope: AppScope = .today,
        initialShowAllApps: Bool = false,
        initialShowSettings: Bool = false,
        initialShowResetConfirmation: Bool = false,
        initialHoveredDayKey: String? = nil,
        initialHoveredHour: Int? = nil,
        initialToastMessage: String? = nil
    ) {
        self.store = store
        self.onRequestAccessibility = onRequestAccessibility
        self.onShareCard = onShareCard
        self.onExportCSV = onExportCSV
        self.onQuit = onQuit
        _insightsTab = State(initialValue: initialInsightsTab)
        _trendSubMode = State(initialValue: initialTrendSubMode)
        _appScope = State(initialValue: initialAppScope)
        _showAllApps = State(initialValue: initialShowAllApps)
        _showSettings = State(initialValue: initialShowSettings)
        _showResetConfirmation = State(initialValue: initialShowResetConfirmation)
        _hoveredDayKey = State(initialValue: initialHoveredDayKey)
        _hoveredHour = State(initialValue: initialHoveredHour)
        _toastMessage = State(initialValue: initialToastMessage)
    }

    // MARK: - Adaptive Design Tokens

    private var isDark: Bool { colorScheme == .dark }
    private var theme: AccentTheme { store.accentTheme }
    private var primaryAccent: Color { theme.primaryColor(isDark: isDark) }
    private var secondaryAccent: Color { theme.secondaryColor(isDark: isDark) }

    private var cardFill: Color {
        isDark ? Color.white.opacity(0.062) : Color.white.opacity(0.80)
    }

    private var cardStroke: Color {
        isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.068)
    }

    private var hairlineDivider: Color {
        isDark ? Color.white.opacity(0.075) : Color.black.opacity(0.06)
    }

    private var mutedBarFill: Color {
        isDark ? Color.white.opacity(0.17) : Color.black.opacity(0.11)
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

    private var sevenDayPeak: Int {
        recentItems.map(\.count).max() ?? 0
    }

    private var appItems: [AppRankItem] {
        switch appScope {
        case .today:
            return store.todayAppBreakdown()
        case .week:
            return store.recentDaysAppBreakdown(count: 7)
        }
    }

    // MARK: - Root Body

    var body: some View {
        ZStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 12) {
                if showSettings {
                    settingsView
                } else {
                    dashboardView
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 12)

            if let toast = toastMessage {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Color(red: 0.22, green: 0.86, blue: 0.56))
                    Text(toast)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6.5)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(red: 0.10, green: 0.11, blue: 0.15).opacity(0.96))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: Color.black.opacity(0.30), radius: 10, x: 0, y: 4)
                .padding(.top, 10)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .frame(width: 344)
        .fixedSize(horizontal: true, vertical: true)
    }

    private func showToast(_ text: String) {
        withAnimation(.easeOut(duration: 0.18)) {
            toastMessage = text
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            withAnimation(.easeIn(duration: 0.2)) {
                if toastMessage == text {
                    toastMessage = nil
                }
            }
        }
    }

    // MARK: - Main Dashboard

    @ViewBuilder
    private var dashboardView: some View {
        headerSection

        if !store.hasAccessibilityPermission {
            permissionBanner
        }

        heroCard

        insightsCard

        dashboardFooter
    }

    // MARK: - Header

    private var statusDotColor: Color {
        if !store.hasAccessibilityPermission {
            return Color.orange
        }
        return store.isPaused ? Color.orange : Color(red: 0.16, green: 0.80, blue: 0.48)
    }

    private var headerSection: some View {
        HStack(alignment: .center, spacing: 10) {
            // Signature mini app badge
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(theme.gradient(isDark: isDark))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.75)
                    )
                Text("字")
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }
            .frame(width: 28, height: 28)
            .shadow(color: primaryAccent.opacity(isDark ? 0.34 : 0.22), radius: 4, x: 0, y: 1.5)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("每日字数统计")
                        .font(.system(size: 13.5, weight: .semibold))
                        .lineLimit(1)

                    if store.currentStreakDays >= 2 {
                        HStack(spacing: 2.5) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 9))
                            Text("\(store.currentStreakDays)天")
                                .font(.system(size: 9.5, weight: .semibold))
                                .monospacedDigit()
                        }
                        .foregroundColor(Color(red: 0.96, green: 0.50, blue: 0.14))
                        .padding(.horizontal, 5.5)
                        .padding(.vertical, 1.5)
                        .background(
                            Capsule()
                                .fill(Color(red: 0.98, green: 0.52, blue: 0.16).opacity(isDark ? 0.19 : 0.12))
                        )
                    }
                }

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

            Spacer(minLength: 4)

            HStack(spacing: 6) {
                headerIconButton(
                    systemName: "square.and.arrow.up",
                    isActive: false,
                    activeColor: primaryAccent,
                    helpText: "复制今日战报卡片"
                ) {
                    if onShareCard() {
                        showToast("已复制战报卡片到剪贴板")
                    }
                }

                headerIconButton(
                    systemName: store.isPaused ? "play.fill" : "pause.fill",
                    isActive: store.isPaused,
                    activeColor: .orange,
                    helpText: store.isPaused ? "恢复统计" : "暂停统计"
                ) {
                    store.isPaused.toggle()
                }

                headerIconButton(
                    systemName: "gearshape.fill",
                    isActive: false,
                    activeColor: primaryAccent,
                    helpText: "偏好设置"
                ) {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        showSettings = true
                    }
                }
            }
        }
    }

    private func headerIconButton(
        systemName: String,
        isActive: Bool,
        activeColor: Color,
        helpText: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(isActive ? activeColor : .secondary)
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                        .fill(isActive
                              ? activeColor.opacity(isDark ? 0.22 : 0.14)
                              : (isDark ? Color.white.opacity(0.075) : Color.black.opacity(0.045)))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                        .strokeBorder(
                            isActive ? activeColor.opacity(0.42) : cardStroke,
                            lineWidth: 0.75
                        )
                )
                .clipShape(RoundedRectangle(cornerRadius: 7.5, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(helpText)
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
                .shadow(color: Color.orange.opacity(isDark ? 0.25 : 0.20), radius: 2, x: 0, y: 1)
            }
            .buttonStyle(.plain)
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color.orange.opacity(isDark ? 0.14 : 0.10))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(Color.orange.opacity(isDark ? 0.34 : 0.28), lineWidth: 0.75)
                )
        )
    }

    // MARK: - Signature Hero Card

    private var heroCard: some View {
        let goalProgress = store.dailyGoalProgress
        let goalMet = store.isGoalAchieved
        let emerald = Color(red: 0.14, green: 0.78, blue: 0.50)

        return ZStack(alignment: .topTrailing) {
            // Subtle ambient glow inside card
            RadialGradient(
                colors: [
                    (goalMet ? emerald : primaryAccent).opacity(isDark ? 0.18 : 0.10),
                    Color.clear
                ],
                center: .topTrailing,
                startRadius: 4,
                endRadius: 150
            )
            .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Text("今日输入")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)

                            heroStatusBadge
                        }

                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Text(Self.formatNumber(store.todayPrimaryCount))
                                .font(.system(size: 38, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.68)

                            Text(store.countMode.unitLabel)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }

                        heroRhythmCaption
                    }

                    Spacer(minLength: 4)

                    // Luminous Circular Goal Ring
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            showSettings = true
                        }
                    } label: {
                        ZStack {
                            Circle()
                                .stroke(isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.065), lineWidth: 6.5)

                            Circle()
                                .trim(from: 0, to: CGFloat(min(1.0, max(0.0, goalProgress))))
                                .stroke(
                                    theme.ringGradient(isDark: isDark, goalAchieved: goalMet),
                                    style: StrokeStyle(lineWidth: 6.5, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .shadow(
                                    color: (goalMet ? emerald : primaryAccent).opacity(isDark ? 0.42 : 0.25),
                                    radius: 4.5,
                                    x: 0,
                                    y: 0
                                )

                            VStack(spacing: 0.5) {
                                if goalMet {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundColor(emerald)
                                }
                                Text("\(Int((goalProgress * 100).rounded()))%")
                                    .font(.system(size: goalMet ? 11.5 : 13, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                            }
                        }
                        .frame(width: 64, height: 64)
                    }
                    .buttonStyle(.plain)
                    .help("每日目标：\(Self.formatNumber(store.dailyGoal)) \(store.countMode.unitLabel)（点击调整）")
                }

                Rectangle()
                    .fill(hairlineDivider)
                    .frame(height: 1)

                HStack(spacing: 0) {
                    metricCell(
                        dotColor: primaryAccent,
                        title: "中文",
                        value: "\(Self.formatNumber(store.todayStats.cjkChars)) 字"
                    )
                    Rectangle()
                        .fill(hairlineDivider)
                        .frame(width: 1, height: 24)
                    metricCell(
                        dotColor: Color(red: 0.14, green: 0.72, blue: 0.68),
                        title: "英文",
                        value: "\(Self.formatNumber(store.todayStats.englishWords)) 词"
                    )
                    Rectangle()
                        .fill(hairlineDivider)
                        .frame(width: 1, height: 24)
                    metricCell(
                        dotColor: secondaryAccent,
                        title: "击键",
                        value: "\(Self.formatNumber(store.todayStats.keystrokes)) 次"
                    )
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
        }
        .background(cardFill)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(cardStroke, lineWidth: 0.75)
        )
    }

    @ViewBuilder
    private var heroStatusBadge: some View {
        let emerald = Color(red: 0.12, green: 0.74, blue: 0.45)
        if store.isPaused {
            Text("已暂停")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.orange)
                .padding(.horizontal, 6.5)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color.orange.opacity(isDark ? 0.20 : 0.13)))
                .lineLimit(1)
        } else if store.isGoalAchieved {
            HStack(spacing: 3) {
                Image(systemName: "sparkles")
                    .font(.system(size: 8.5, weight: .semibold))
                Text("目标达成")
                    .font(.system(size: 10, weight: .semibold))
            }
            .foregroundColor(emerald)
            .padding(.horizontal, 6.5)
            .padding(.vertical, 2)
            .background(Capsule().fill(emerald.opacity(isDark ? 0.18 : 0.12)))
            .lineLimit(1)
        } else if let pct = store.deltaVsYesterdayPercent {
            let isPositive = pct >= 0
            let sign = pct > 0 ? "+" : ""
            let badgeColor: Color = isPositive ? emerald : Color.secondary
            Text("较昨日 \(sign)\(pct)%")
                .font(.system(size: 10, weight: .medium))
                .monospacedDigit()
                .foregroundColor(badgeColor)
                .padding(.horizontal, 6.5)
                .padding(.vertical, 2)
                .background(Capsule().fill(badgeColor.opacity(isDark ? 0.17 : 0.11)))
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private var heroRhythmCaption: some View {
        if store.currentWPM > 0 {
            HStack(spacing: 4) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 9.5))
                    .foregroundColor(primaryAccent)
                Text("实时 \(store.currentWPM) \(store.countMode.unitLabel)/分 · 目标 \(Self.formatNumber(store.dailyGoal))")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        } else if let peak = store.todayPeakHour() {
            HStack(spacing: 4) {
                Image(systemName: "clock.fill")
                    .font(.system(size: 9.5))
                    .foregroundColor(.secondary.opacity(0.75))
                Text("高峰 \(String(format: "%02d:00", peak.hour)) · \(Self.formatNumber(peak.count)) \(store.countMode.unitLabel)")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        } else {
            Text("目标 \(Self.formatNumber(store.dailyGoal)) \(store.countMode.unitLabel) · \(store.countMode.descriptionText)")
                .font(.system(size: 10.5))
                .foregroundColor(.secondary.opacity(0.85))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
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

    // MARK: - Unified Insights Card

    private var insightsCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            // Card Top Navigation
            HStack(alignment: .center, spacing: 8) {
                segmentedPill(
                    options: InsightsTab.allCases,
                    selection: $insightsTab,
                    titleFor: { $0.displayName },
                    width: 146,
                    height: 24,
                    fontSize: 11
                )

                Spacer(minLength: 4)

                switch insightsTab {
                case .apps:
                    segmentedPill(
                        options: AppScope.allCases,
                        selection: $appScope,
                        titleFor: { $0.displayName },
                        width: 78,
                        height: 22,
                        fontSize: 10
                    )
                case .trend:
                    segmentedPill(
                        options: TrendSubMode.allCases,
                        selection: $trendSubMode,
                        titleFor: { $0.displayName },
                        width: 78,
                        height: 22,
                        fontSize: 10
                    )
                case .hourly:
                    if let h = hoveredHour {
                        let hours = store.todayHourlyCounts()
                        let c = (h >= 0 && h < 24) ? hours[h] : 0
                        Text("\(String(format: "%02d:00", h)) · \(Self.formatNumber(c)) \(store.countMode.unitLabel)")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(primaryAccent)
                            .monospacedDigit()
                            .lineLimit(1)
                    } else {
                        Text("活跃 \(store.todayActiveHoursCount()) 小时")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                }
            }

            switch insightsTab {
            case .apps:
                appsTabContent
            case .trend:
                if trendSubMode == .sevenDays {
                    sevenDaysChartContent
                } else {
                    heatmapContent
                }
            case .hourly:
                hourlyRhythmContent
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(cardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(cardStroke, lineWidth: 0.75)
                )
        )
    }

    // MARK: - Insights Tab 1: Apps

    private var appsTabContent: some View {
        let items = appItems
        let visibleItems = showAllApps ? Array(items.prefix(8)) : Array(items.prefix(4))
        let maxAppCount = max(items.first?.count ?? 0, 1)

        return VStack(spacing: 8) {
            if items.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "square.grid.2x2")
                        .font(.system(size: 18))
                        .foregroundColor(.secondary.opacity(0.5))
                    Text("开始输入后将自动统计各应用字数")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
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
                            Text(showAllApps ? "收起列表" : "展开其余 \(items.count - 4) 个应用")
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
    }

    private func appRow(item: AppRankItem, rank: Int, maxCount: Int) -> some View {
        let ratio = max(0.03, min(1.0, Double(item.count) / Double(max(1, maxCount))))
        let percentText = "\(Int((item.share * 100).rounded()))%"
        let isHovered = hoveredAppID == item.id

        return HStack(alignment: .center, spacing: 9) {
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
                        Capsule()
                            .fill(isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.065))

                        Capsule()
                            .fill(theme.appRankFill(rank: rank, isDark: isDark))
                            .frame(width: max(4, geo.size.width * ratio))
                    }
                }
                .frame(height: 4.5)
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2.5)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isHovered ? (isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.035)) : Color.clear)
        )
        .onHover { inside in
            hoveredAppID = inside ? item.id : (hoveredAppID == item.id ? nil : hoveredAppID)
        }
        .help("\(item.name)：中文 \(Self.formatNumber(item.cjkChars)) 字 · 英文 \(Self.formatNumber(item.englishWords)) 词 · 击键 \(Self.formatNumber(item.keystrokes)) 次")
    }

    @ViewBuilder
    private func appIconView(bundleID: String, name: String, rank: Int) -> some View {
        if let nsImage = AppIconCache.icon(forBundleID: bundleID) {
            Image(nsImage: nsImage)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: 20, height: 20)
                .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
        } else {
            let initial = name.first.map { String($0).uppercased() } ?? "A"
            ZStack {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(primaryAccent.opacity(isDark ? 0.24 : 0.14))
                Text(initial)
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .foregroundColor(primaryAccent)
            }
            .frame(width: 20, height: 20)
        }
    }

    // MARK: - Insights Tab 2A: 7-Day Bar Chart

    private var sevenDaysChartContent: some View {
        let items = recentItems
        let maxCount = max(items.map(\.count).max() ?? 0, 1)
        let barAreaHeight: CGFloat = 68
        let avgRatio = CGFloat(sevenDayAverage) / CGFloat(maxCount)

        return VStack(alignment: .leading, spacing: 9) {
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
                    .frame(height: 110)
                    .allowsHitTesting(false)
                } else {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        Path { path in
                            path.move(to: CGPoint(x: 0, y: 0.5))
                            path.addLine(to: CGPoint(x: 290, y: 0.5))
                        }
                        .stroke(
                            isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.12),
                            style: StrokeStyle(lineWidth: 1, dash: [3, 3])
                        )
                        .frame(height: 1)
                        .padding(.bottom, max(2, min(barAreaHeight - 2, avgRatio * barAreaHeight)) + 24)
                    }
                    .frame(height: 110)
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
                                .foregroundColor((item.isToday || isHovered) ? primaryAccent : .secondary)
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .frame(height: 14)

                            Spacer(minLength: 4).frame(height: 4)

                            ZStack(alignment: .bottom) {
                                Color.clear
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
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
                                        .background(Capsule().fill(primaryAccent))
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
                            hoveredDayKey = inside ? item.dateKey : (hoveredDayKey == item.dateKey ? nil : hoveredDayKey)
                        }
                    }
                }
            }

            Rectangle().fill(hairlineDivider).frame(height: 1)

            HStack {
                if let hoveredKey = hoveredDayKey,
                   let hoveredItem = items.first(where: { $0.dateKey == hoveredKey }) {
                    Text("\(hoveredItem.fullDateLabel)：\(Self.formatNumber(hoveredItem.count)) \(store.countMode.unitLabel)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(primaryAccent)
                        .monospacedDigit()
                } else {
                    Text("合计 \(Self.formatNumber(sevenDayTotal))")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                    Spacer()
                    Text("日均 \(Self.formatNumber(sevenDayAverage))")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                    Spacer()
                    Text("最高 \(Self.formatNumber(sevenDayPeak))")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                }
            }
            .lineLimit(1)
        }
    }

    private func barShapeStyle(isToday: Bool, isHovered: Bool) -> AnyShapeStyle {
        if isToday {
            return AnyShapeStyle(theme.verticalBarGradient(isDark: isDark))
        }
        if isHovered {
            return AnyShapeStyle(primaryAccent.opacity(0.68))
        }
        return AnyShapeStyle(mutedBarFill)
    }

    // MARK: - Insights Tab 2B: 5-Week GitHub-Style Heatmap

    private var heatmapContent: some View {
        let rows = store.heatmapGrid(weeks: 5)
        let allItems = rows.flatMap { $0 }
        let activeDays = allItems.filter { !$0.isFuture && $0.count > 0 }.count
        let weekdayHeaders = ["一", "二", "三", "四", "五", "六", "日"]

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                ForEach(weekdayHeaders, id: \.self) { label in
                    Text(label)
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundColor(.secondary.opacity(0.75))
                        .frame(maxWidth: .infinity)
                }
            }

            VStack(spacing: 5) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 6) {
                        ForEach(row) { item in
                            let isHovered = hoveredHeatmapKey == item.dateKey
                            RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                .fill(item.isFuture ? Color.clear : theme.heatmapColor(level: item.intensityLevel, isDark: isDark))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                        .strokeBorder(
                                            item.isToday
                                                ? (isDark ? Color.white.opacity(0.85) : primaryAccent)
                                                : (isHovered ? primaryAccent.opacity(0.75) : (item.isFuture ? hairlineDivider.opacity(0.5) : Color.clear)),
                                            lineWidth: item.isToday ? 1.4 : 1.0
                                        )
                                )
                                .frame(maxWidth: .infinity)
                                .frame(height: 18)
                                .contentShape(Rectangle())
                                .onHover { inside in
                                    guard !item.isFuture else { return }
                                    hoveredHeatmapKey = inside ? item.dateKey : (hoveredHeatmapKey == item.dateKey ? nil : hoveredHeatmapKey)
                                }
                                .help(item.isFuture ? "" : "\(item.fullDateLabel)：\(Self.formatNumber(item.count)) \(store.countMode.unitLabel)")
                        }
                    }
                }
            }

            Rectangle().fill(hairlineDivider).frame(height: 1)
                .padding(.top, 2)

            HStack {
                if let key = hoveredHeatmapKey,
                   let found = allItems.first(where: { $0.dateKey == key }) {
                    Text("\(found.fullDateLabel) · \(Self.formatNumber(found.count)) \(store.countMode.unitLabel)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(primaryAccent)
                        .monospacedDigit()
                } else {
                    Text("近 5 周活跃 \(activeDays) 天 · 连续 \(store.currentStreakDays) 天")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                }

                Spacer(minLength: 4)

                HStack(spacing: 3) {
                    Text("少")
                        .font(.system(size: 9.5))
                        .foregroundColor(.secondary.opacity(0.75))
                    ForEach(0..<5, id: \.self) { level in
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(theme.heatmapColor(level: level, isDark: isDark))
                            .frame(width: 8, height: 8)
                    }
                    Text("多")
                        .font(.system(size: 9.5))
                        .foregroundColor(.secondary.opacity(0.75))
                }
            }
        }
    }

    // MARK: - Insights Tab 3: 24-Hour Rhythm

    private var hourlyRhythmContent: some View {
        let hours = store.todayHourlyCounts()
        let maxVal = max(hours.max() ?? 0, 1)
        let peak = store.todayPeakHour()
        let barAreaHeight: CGFloat = 68

        return VStack(alignment: .leading, spacing: 8) {
            ZStack {
                if peak == nil {
                    Text("今日开始输入后将绘制 24 小时节律")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary.opacity(0.75))
                        .padding(.bottom, 10)
                        .allowsHitTesting(false)
                }

                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(0..<24, id: \.self) { hour in
                        let val = hours[hour]
                        let ratio = CGFloat(val) / CGFloat(maxVal)
                        let barH = val > 0 ? max(5, ratio * barAreaHeight) : 3
                        let isPeak = peak?.hour == hour && val > 0
                        let isHovered = hoveredHour == hour

                        ZStack(alignment: .bottom) {
                            Color.clear
                            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                .fill(hourlyBarFill(val: val, isPeak: isPeak, isHovered: isHovered))
                                .frame(height: barH)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: barAreaHeight)
                        .contentShape(Rectangle())
                        .onHover { inside in
                            hoveredHour = inside ? hour : (hoveredHour == hour ? nil : hoveredHour)
                        }
                        .help("\(String(format: "%02d:00", hour))–\(String(format: "%02d:00", (hour + 1) % 24))：\(Self.formatNumber(val)) \(store.countMode.unitLabel)")
                    }
                }
            }

            HStack {
                Text("00")
                Spacer()
                Text("06")
                Spacer()
                Text("12")
                Spacer()
                Text("18")
                Spacer()
                Text("23")
            }
            .font(.system(size: 9.5))
            .foregroundColor(.secondary.opacity(0.75))
            .monospacedDigit()

            Rectangle().fill(hairlineDivider).frame(height: 1)

            HStack {
                if let peak {
                    HStack(spacing: 4) {
                        Image(systemName: "waveform.path.ecg")
                            .font(.system(size: 10))
                            .foregroundColor(primaryAccent)
                        Text("巅峰 \(String(format: "%02d:00", peak.hour))–\(String(format: "%02d:00", (peak.hour + 1) % 24)) · \(Self.formatNumber(peak.count)) \(store.countMode.unitLabel)")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                } else {
                    Text("尚未记录今日时段分布")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
        }
    }

    private func hourlyBarFill(val: Int, isPeak: Bool, isHovered: Bool) -> AnyShapeStyle {
        if isPeak || isHovered {
            return AnyShapeStyle(theme.verticalBarGradient(isDark: isDark))
        }
        if val > 0 {
            return AnyShapeStyle(primaryAccent.opacity(isDark ? 0.50 : 0.44))
        }
        return AnyShapeStyle(mutedBarFill.opacity(0.65))
    }

    // MARK: - Dashboard Footer

    private var dashboardFooter: some View {
        HStack {
            HStack(spacing: 4) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 9))
                Text("纯本地运行 · 不上传文本")
                    .font(.system(size: 10.5))
            }
            .foregroundColor(.secondary.opacity(0.75))

            Spacer()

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
        }
        .padding(.horizontal, 2)
    }

    // MARK: - Preferences View

    @ViewBuilder
    private var settingsView: some View {
        // Settings Header (mathematically centered title)
        ZStack {
            Text("偏好设置")
                .font(.system(size: 13.5, weight: .semibold))
                .frame(maxWidth: .infinity)

            HStack {
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        showSettings = false
                        showResetConfirmation = false
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .semibold))
                        Text("返回")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(primaryAccent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(primaryAccent.opacity(isDark ? 0.15 : 0.10))
                    )
                }
                .buttonStyle(.plain)

                Spacer()
            }
        }

        // Card 1: Daily Goal & Appearance
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("每日目标")
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    HStack(spacing: 6) {
                        stepperMiniButton(systemName: "minus") {
                            store.dailyGoal = max(500, store.dailyGoal - 500)
                        }
                        Text("\(Self.formatNumber(store.dailyGoal)) \(store.countMode.unitLabel)")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .frame(minWidth: 62)
                        stepperMiniButton(systemName: "plus") {
                            store.dailyGoal = min(50_000, store.dailyGoal + 500)
                        }
                    }
                }

                HStack(spacing: 6) {
                    ForEach([1000, 2000, 3000, 5000], id: \.self) { preset in
                        let selected = store.dailyGoal == preset
                        Button {
                            store.dailyGoal = preset
                        } label: {
                            Text(Self.compactCount(preset))
                                .font(.system(size: 10.5, weight: selected ? .semibold : .regular))
                                .monospacedDigit()
                                .foregroundColor(selected ? .white : .secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                                .background(
                                    RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                        .fill(selected ? AnyShapeStyle(theme.gradient(isDark: isDark)) : AnyShapeStyle(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.05)))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            Rectangle().fill(hairlineDivider).frame(height: 1).padding(.leading, 12)

            HStack {
                Text("状态栏样式")
                    .font(.system(size: 12))
                Spacer()
                segmentedPill(
                    options: StatusBarStyle.allCases,
                    selection: $store.statusBarStyle,
                    titleFor: { $0.displayName },
                    width: 152,
                    height: 24,
                    fontSize: 10.5
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)

            Rectangle().fill(hairlineDivider).frame(height: 1).padding(.leading, 12)

            HStack {
                Text("主题配色")
                    .font(.system(size: 12))
                Spacer()
                HStack(spacing: 8) {
                    ForEach(AccentTheme.allCases) { item in
                        let isSelected = store.accentTheme == item
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) {
                                store.accentTheme = item
                            }
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(item.swatchGradient)
                                    .frame(width: 18, height: 18)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(
                                                isDark ? Color.white.opacity(0.22) : Color.black.opacity(0.10),
                                                lineWidth: 0.75
                                            )
                                    )
                                if isSelected {
                                    Circle()
                                        .strokeBorder(isDark ? Color.white : Color.primary, lineWidth: 1.8)
                                        .frame(width: 23, height: 23)
                                }
                            }
                            .frame(width: 24, height: 24)
                        }
                        .buttonStyle(.plain)
                        .help(item.displayName)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(cardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(cardStroke, lineWidth: 0.75)
                )
        )

        // Card 2: Counting Rules
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("统计口径")
                        .font(.system(size: 12))
                    Text(store.countMode.descriptionText)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                Spacer()
                segmentedPill(
                    options: CountMode.allCases,
                    selection: $store.countMode,
                    titleFor: { $0.displayName },
                    width: 112,
                    height: 24,
                    fontSize: 11
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Rectangle().fill(hairlineDivider).frame(height: 1).padding(.leading, 12)

            HStack {
                Text("拼音估算")
                    .font(.system(size: 12))
                Spacer()
                segmentedPill(
                    options: PinyinMode.allCases,
                    selection: $store.pinyinMode,
                    titleFor: { $0.displayName },
                    width: 112,
                    height: 24,
                    fontSize: 11
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
        }
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(cardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(cardStroke, lineWidth: 0.75)
                )
        )

        // Card 3: System & Data
        VStack(spacing: 0) {
            HStack {
                Text("开机自动启动")
                    .font(.system(size: 12))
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

            Rectangle().fill(hairlineDivider).frame(height: 1).padding(.leading, 12)

            Button {
                onExportCSV()
            } label: {
                HStack {
                    Image(systemName: "arrow.down.doc")
                        .font(.system(size: 11.5))
                        .foregroundColor(primaryAccent)
                    Text("导出历史数据 (CSV)")
                        .font(.system(size: 12))
                        .foregroundColor(.primary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.secondary.opacity(0.6))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Rectangle().fill(hairlineDivider).frame(height: 1).padding(.leading, 12)

            HStack(spacing: 6) {
                if showResetConfirmation {
                    Text("确认清零今日数据？")
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Button {
                        store.resetToday()
                        showResetConfirmation = false
                        showToast("已清零今日数据")
                    } label: {
                        Text("清零")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3.5)
                            .background(
                                RoundedRectangle(cornerRadius: 5.5, style: .continuous)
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
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3.5)
                            .background(
                                RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                    .fill(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.055))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                    .strokeBorder(cardStroke, lineWidth: 0.75)
                            )
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        showResetConfirmation = true
                    } label: {
                        HStack {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 11))
                                .foregroundColor(Color(red: 0.90, green: 0.34, blue: 0.34))
                            Text("清零今日数据")
                                .font(.system(size: 12))
                                .foregroundColor(Color(red: 0.90, green: 0.34, blue: 0.34))
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
        }
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(cardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(cardStroke, lineWidth: 0.75)
                )
        )
    }

    private func stepperMiniButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.primary)
                .frame(width: 22, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.06))
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Shared Segmented Control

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
                                    RoundedRectangle(cornerRadius: max(4.5, height * 0.25), style: .continuous)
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
            RoundedRectangle(cornerRadius: max(5.5, height * 0.31), style: .continuous)
                .fill(isDark ? Color.white.opacity(0.065) : Color.black.opacity(0.055))
        )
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
            if value % 1000 == 0 {
                return "\(value / 1000)k"
            }
            return String(format: "%.1fk", Double(value) / 1_000.0)
        }
        return "\(value)"
    }
}

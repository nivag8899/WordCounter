import SwiftUI
import AppKit

enum PopoverScreen: Equatable {
    case dashboard
    case frogDex
    case settings
}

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
    @State private var screen: PopoverScreen
    @State private var insightsTab: InsightsTab
    @State private var trendSubMode: TrendSubMode
    @State private var appScope: AppScope
    @State private var showAllApps: Bool
    @State private var showResetConfirmation: Bool
    @State private var hoveredDayKey: String?
    @State private var hoveredHeatmapKey: String?
    @State private var hoveredHour: Int?
    @State private var hoveredAppID: String?
    @State private var previewMember: FrogTier?
    @State private var selectedMember: FrogTier?
    @State private var activeFrogQuip: String?
    @State private var toastMessage: String?

    init(
        store: StatsStore,
        onRequestAccessibility: @escaping () -> Void,
        onShareCard: @escaping () -> Bool = { false },
        onExportCSV: @escaping () -> Void = {},
        onQuit: @escaping () -> Void,
        initialScreen: PopoverScreen = .dashboard,
        initialInsightsTab: InsightsTab = .trend,
        initialTrendSubMode: TrendSubMode = .sevenDays,
        initialAppScope: AppScope = .today,
        initialShowAllApps: Bool = false,
        initialShowResetConfirmation: Bool = false,
        initialHoveredDayKey: String? = nil,
        initialHoveredHour: Int? = nil
    ) {
        self.store = store
        self.onRequestAccessibility = onRequestAccessibility
        self.onShareCard = onShareCard
        self.onExportCSV = onExportCSV
        self.onQuit = onQuit
        _screen = State(initialValue: initialScreen)
        _insightsTab = State(initialValue: initialInsightsTab)
        _trendSubMode = State(initialValue: initialTrendSubMode)
        _appScope = State(initialValue: initialAppScope)
        _showAllApps = State(initialValue: initialShowAllApps)
        _showResetConfirmation = State(initialValue: initialShowResetConfirmation)
        _hoveredDayKey = State(initialValue: initialHoveredDayKey)
        _hoveredHour = State(initialValue: initialHoveredHour)
    }

    // MARK: - Palette

    private var isDark: Bool { colorScheme == .dark }

    private var primaryInk: Color {
        isDark ? Color.white.opacity(0.97) : Color(white: 0.09)
    }

    private var secondaryInk: Color {
        isDark ? Color.white.opacity(0.73) : Color.black.opacity(0.62)
    }

    private var tertiaryInk: Color {
        isDark ? Color.white.opacity(0.38) : Color.black.opacity(0.34)
    }

    private var accentInk: Color {
        isDark ? Color(red: 1, green: 0.82, blue: 0.30) : Color(red: 0.72, green: 0.39, blue: 0.035)
    }

    private var highlightInk: Color {
        isDark ? Color(red: 1, green: 0.65, blue: 0.22) : Color(red: 1, green: 0.74, blue: 0.12)
    }

    private var warmOrange: Color {
        Color(red: 0.95, green: 0.49, blue: 0.12)
    }

    private var hairline: Color {
        isDark ? Color.white.opacity(0.085) : Color.black.opacity(0.065)
    }

    private var mutedBarFill: Color {
        isDark ? Color.white.opacity(0.20) : Color(red: 0.88, green: 0.87, blue: 0.84)
    }

    private var pondState: FrogPondState {
        store.todayPondState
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

    // MARK: - Root

    var body: some View {
        ZStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 12) {
                switch screen {
                case .dashboard:
                    dashboardView
                case .frogDex:
                    frogDexView
                case .settings:
                    settingsView
                }
            }
            .padding(14)

            if let toast = toastMessage {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(accentInk)
                    Text(toast)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(primaryInk)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .liquidGlassControl(in: Capsule(), isDark: isDark, interactive: false)
                .shadow(color: Color.black.opacity(0.20), radius: 10, x: 0, y: 4)
                .padding(.top, 10)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .foregroundStyle(primaryInk)
        .frame(width: 344)
        .clipped()
        .background((isDark ? Color(white: 0.075) : Color(white: 0.99)).opacity(0.44))
        .fixedSize(horizontal: true, vertical: true)
    }

    private func showToast(_ text: String) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
            toastMessage = text
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation(.easeOut(duration: 0.2)) {
                if toastMessage == text {
                    toastMessage = nil
                }
            }
        }
    }

    // MARK: - Today

    @ViewBuilder
    private var dashboardView: some View {
        let pond = pondState
        let current = previewMember.flatMap { pond.frogs.contains($0) ? $0 : nil }
            ?? pond.highestTier ?? .babyFrog

        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                PortraitLight(tier: current)
                    .mask(LinearGradient(stops: [.init(color: .white, location: 0.75), .init(color: .clear, location: 1)],
                                         startPoint: .top, endPoint: .bottom))
                coverPortrait(current, pond: pond)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                HStack(spacing: 8) {
                    Image(systemName: "sun.max.fill")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(warmOrange)
                    Text("今日输入").font(.system(size: 13, weight: .semibold))
                    Spacer()
                    HStack(spacing: 3) {
                        glassIconButton(systemName: "square.and.arrow.up", helpText: "复制今日战报") {
                            showToast(onShareCard() ? "已复制今日战报" : "复制失败")
                        }
                        glassIconButton(systemName: "gearshape", helpText: "设置") { screen = .settings }
                    }
                    .padding(.horizontal, 4)
                    .liquidGlassControl(in: Capsule(), isDark: isDark, interactive: false)
                }
                .padding(.leading, 22)
                .padding(.trailing, 16)
                .padding(.top, 14)

                VStack(alignment: .leading, spacing: 7) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(Self.formatNumber(store.todayPrimaryCount))
                            .font(.system(size: 65, weight: .bold))
                            .tracking(-1.8)
                            .minimumScaleFactor(0.39)
                            .offset(x: -2)
                        Text(store.countMode.unitLabel)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(secondaryInk)
                            .fixedSize()
                    }
                    .lineLimit(1)
                    .frame(height: 74)

                    HStack(spacing: 6) {
                        if let pct = store.deltaVsYesterdayPercent {
                            Text("比昨日")
                            HStack(spacing: 1.5) {
                                if pct != 0 {
                                    Image(systemName: pct < 0 ? "arrow.down.right" : "arrow.up.right")
                                }
                                Text("\(abs(pct))%")
                            }
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(pct > 0 ? (isDark ? Color.mint : Color(red: 0.06, green: 0.48, blue: 0.31)) : secondaryInk)
                        } else {
                            Text(store.todayDisplayDateString)
                        }
                        if store.currentWPM > 0 {
                            Text("·  \(store.currentWPM)/分")
                        }
                    }
                    .foregroundStyle(secondaryInk)
                    .font(.system(size: 11.5, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                }
                .padding(.top, 53)
                .padding(.leading, 21)
                .frame(width: 207, alignment: .leading)

                metricStrip
                    .padding(.horizontal, 15)
                    .padding(.top, 173)
            }
            .frame(height: 239)

            collectionButton.padding(.horizontal, 20)
        }
        .padding(.horizontal, -14)
        .padding(.top, -14)
        .overlay(alignment: .bottom) {
            Rectangle().fill(hairline).frame(height: 0.75).padding(.horizontal, 6)
        }
        .onChange(of: pond.highestTier) { _ in
            previewMember = nil
            activeFrogQuip = nil
        }

        if !store.hasAccessibilityPermission { permissionBanner }
        insightsSection
    }

    private func coverPortrait(_ member: FrogTier, pond: FrogPondState) -> some View {
        Button {
            let i = pond.frogs.firstIndex(of: member) ?? 0
            let next = pond.frogs.isEmpty ? member : pond.frogs[(i + 1) % pond.frogs.count]
            previewMember = next
            activeFrogQuip = next.quip
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                if activeFrogQuip == next.quip { activeFrogQuip = nil }
            }
        } label: {
            CoverPortrait(tier: member)
                .frame(width: 344, height: 239)
                .frame(width: 136, height: 239, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(pond.frogs.count > 1 ? "\(member.name) · 点按切换今日成员" : member.name)
        .accessibilityLabel(member.name)
    }

    private var metricStrip: some View {
        let shape = RoundedRectangle(cornerRadius: 21, style: .continuous)
        return HStack(spacing: 0) {
            metric("中文", store.todayStats.cjkChars)
            separator
            metric("英文", store.todayStats.englishWords)
            separator
            metric("击键", store.todayStats.keystrokes)
        }
        .frame(height: 66)
        .background {
            shape.fill(isDark ? Color(white: 0.08).opacity(0.28) : .white.opacity(0.15))
                .shadow(color: .black.opacity(0.28), radius: 8, y: 3)
        }
        .statisticGlass(shape: shape, dark: isDark)
    }

    private func metric(_ name: String, _ count: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(secondaryInk)
            Text(Self.formatNumber(count))
                .font(.system(size: 20, weight: .semibold))
                .tracking(-0.4)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
        }
        .padding(.leading, 20)
        .padding(.trailing, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var separator: some View {
        Rectangle().fill(primaryInk.opacity(0.13)).frame(width: 0.6, height: 26)
    }

    private var collectionButton: some View {
        let pond = pondState
        return Button {
            selectedMember = nil
            screen = .frogDex
        } label: {
            HStack(spacing: 7) {
                ZStack {
                    Circle().stroke(hairline, lineWidth: 2.5)
                    Circle().trim(from: 0, to: pond.progress)
                        .stroke(warmOrange, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 14, height: 14)
                Text(activeFrogQuip ?? pond.hint(unit: store.countMode.unitLabel))
                    .foregroundStyle(secondaryInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 1)
                Image(systemName: "book").font(.system(size: 12, weight: .semibold))
                Text("图鉴")
                Text("\(store.unlockedFrogTiers.count)/\(FrogTier.allCases.count)")
                    .foregroundStyle(secondaryInk)
                    .monospacedDigit()
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(secondaryInk)
            }
            .font(.system(size: 11.5, weight: .semibold))
            .frame(height: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("累计 \(store.lifetimeWords.formatted()) 字 · 查看奶家人图鉴")
    }

    private func glassIconButton(
        systemName: String,
        helpText: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(primaryInk.opacity(0.86))
                .frame(width: 28, height: 28)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(helpText)
        .help(helpText)
    }

    // MARK: - Permission Banner (Compact Liquid Glass Orange)

    private var permissionBanner: some View {
        HStack(spacing: 9) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 13))
                .foregroundStyle(warmOrange)

            Text("开启辅助功能权限以统计输入")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(primaryInk)
                .lineLimit(1)

            Spacer(minLength: 4)

            Button {
                onRequestAccessibility()
            } label: {
                Text("前往开启")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4.5)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 0.98, green: 0.56, blue: 0.14), Color(red: 0.90, green: 0.42, blue: 0.08)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .liquidSoftSurface(
            cornerRadius: 14,
            isDark: isDark,
            tint: warmOrange.opacity(isDark ? 0.15 : 0.11)
        )
    }

    // MARK: - Bottom Insights Section

    private var insightsSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .center) {
                glassSegmentedControl(
                    options: InsightsTab.allCases,
                    selection: $insightsTab,
                    titleFor: { $0.displayName },
                    width: 155,
                    height: 29,
                    fontSize: 11
                )

                Spacer(minLength: 6)

                switch insightsTab {
                case .apps:
                    subtleTextToggle(options: AppScope.allCases, selection: $appScope, titleFor: { $0.displayName })
                case .trend:
                    subtleTextToggle(options: TrendSubMode.allCases, selection: $trendSubMode, titleFor: { $0.displayName })
                case .hourly:
                    if let h = hoveredHour {
                        let hours = store.todayHourlyCounts()
                        let c = (h >= 0 && h < 24) ? hours[h] : 0
                        Text("\(String(format: "%02d:00", h)) · \(Self.formatNumber(c)) \(store.countMode.unitLabel)")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(accentInk)
                            .monospacedDigit()
                    } else if let peak = store.todayPeakHour() {
                        Text("高峰 \(String(format: "%02d:00", peak.hour))")
                            .font(.system(size: 10.5))
                            .foregroundStyle(secondaryInk)
                            .monospacedDigit()
                    }
                }
            }

            Group {
                switch insightsTab {
                case .apps:
                    appsContent
                case .trend:
                    if trendSubMode == .sevenDays {
                        sevenDaysContent
                    } else {
                        heatmapContent
                    }
                case .hourly:
                    hourlyContent
                }
            }
            .padding(.horizontal, 3)
            .padding(.vertical, 3)
        }
    }

    private func subtleTextToggle<T: Hashable & Identifiable>(
        options: [T],
        selection: Binding<T>,
        titleFor: @escaping (T) -> String
    ) -> some View {
        HStack(spacing: 2) {
            ForEach(options) { opt in
                let active = selection.wrappedValue == opt
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selection.wrappedValue = opt
                    }
                } label: {
                    Text(titleFor(opt))
                        .font(.system(size: 10.5, weight: active ? .semibold : .regular))
                        .foregroundStyle(active ? primaryInk : secondaryInk)
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 3.5)
                        .background(
                            Capsule()
                                .fill(active ? (isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.07)) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Insights: Apps

    private var appsContent: some View {
        let items = appItems
        let visibleItems = showAllApps ? Array(items.prefix(8)) : Array(items.prefix(4))

        return VStack(spacing: 9) {
            if items.isEmpty {
                Text("开始输入后自动统计各应用字数")
                    .font(.system(size: 11))
                    .foregroundStyle(secondaryInk)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            } else {
                ForEach(Array(visibleItems.enumerated()), id: \.element.id) { index, item in
                    let ratio = max(0.01, min(1, item.share))
                    let percentText = "\(Int((item.share * 100).rounded()))%"
                    let isHovered = hoveredAppID == item.id

                    HStack(alignment: .center, spacing: 9) {
                        if let nsImage = AppIconCache.icon(forBundleID: item.bundleID) {
                            Image(nsImage: nsImage)
                                .resizable()
                                .interpolation(.high)
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 24, height: 24)
                        } else {
                            let initial = item.name.first.map { String($0).uppercased() } ?? "A"
                            ZStack {
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(accentInk.opacity(isDark ? 0.22 : 0.14))
                                Text(initial)
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(accentInk)
                            }
                            .frame(width: 24, height: 24)
                        }

                        VStack(alignment: .leading, spacing: 3.5) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(item.name)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(primaryInk)
                                    .lineLimit(1)
                                    .truncationMode(.tail)

                                Spacer(minLength: 4)

                                Text("\(Self.formatNumber(item.count)) \(store.countMode.unitLabel)")
                                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                    .foregroundStyle(primaryInk)
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)

                                Text(percentText)
                                    .font(.system(size: 10))
                                    .foregroundStyle(secondaryInk)
                                    .monospacedDigit()
                                    .frame(width: 30, alignment: .trailing)
                            }

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.055))
                                    Capsule()
                                        .fill(appBarFill(rank: index))
                                        .frame(width: max(4, geo.size.width * ratio))
                                }
                            }
                            .frame(height: 4)
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(isHovered ? (isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.035)) : Color.clear)
                    )
                    .onHover { inside in
                        hoveredAppID = inside ? item.id : (hoveredAppID == item.id ? nil : hoveredAppID)
                    }
                    .help("\(item.name)：中文 \(Self.formatNumber(item.cjkChars)) 字 · 英文 \(Self.formatNumber(item.englishWords)) 词")
                }

                if items.count > 4 {
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            showAllApps.toggle()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(showAllApps ? "收起" : "其余 \(items.count - 4) 个应用")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(secondaryInk)
                            Image(systemName: showAllApps ? "chevron.up" : "chevron.down")
                                .font(.system(size: 8.5, weight: .semibold))
                                .foregroundStyle(secondaryInk)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 2)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func appBarFill(rank: Int) -> AnyShapeStyle {
        switch rank {
        case 0:
            return AnyShapeStyle(LinearGradient(colors: [accentInk, highlightInk], startPoint: .leading, endPoint: .trailing))
        case 1:
            return AnyShapeStyle(accentInk.opacity(0.72))
        case 2:
            return AnyShapeStyle(highlightInk.opacity(0.70))
        default:
            return AnyShapeStyle(mutedBarFill)
        }
    }

    // MARK: - Insights: 7-Day Bar Chart

    private var sevenDaysContent: some View {
        let items = recentItems
        let maxCount = max(items.map(\.count).max() ?? 0, 1)
        let fill = LinearGradient(colors: [Color(red: 1, green: 0.84, blue: 0.35), Color(red: 1, green: 0.65, blue: 0.08)],
                                  startPoint: .top, endPoint: .bottom)
        return VStack(spacing: 5) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(items) { item in
                    let active = item.isToday || hoveredDayKey == item.id
                    VStack(spacing: 5) {
                        Text(item.count == 0 ? "–" : Self.formatNumber(item.count))
                            .font(.system(size: 10.5, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.68)
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(active ? AnyShapeStyle(fill) : AnyShapeStyle(mutedBarFill.gradient))
                            .frame(width: 27, height: max(3, CGFloat(item.count) / CGFloat(maxCount) * 64))
                        Text(item.isToday ? "今天" : "周\(item.label)")
                            .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                    }
                    .foregroundStyle(active ? primaryInk : secondaryInk)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .contentShape(Rectangle())
                    .onHover { inside in
                        hoveredDayKey = inside ? item.id : (hoveredDayKey == item.id ? nil : hoveredDayKey)
                    }
                }
            }
            .frame(height: 105)
            .help("近 7 天合计 \(Self.formatNumber(sevenDayTotal)) · 日均 \(Self.formatNumber(sevenDayAverage)) · 连续 \(store.currentStreakDays) 天")
        }
    }

    // MARK: - Insights: 5-Week Heatmap

    private var heatmapContent: some View {
        let rows = store.heatmapGrid(weeks: 5)
        let allItems = rows.flatMap { $0 }
        let activeDays = allItems.filter { !$0.isFuture && $0.count > 0 }.count
        let weekdayHeaders = ["一", "二", "三", "四", "五", "六", "日"]

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                ForEach(weekdayHeaders, id: \.self) { label in
                    Text(label)
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(secondaryInk)
                        .frame(maxWidth: .infinity)
                }
            }

            VStack(spacing: 5) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 5) {
                        ForEach(row) { item in
                            let isHovered = hoveredHeatmapKey == item.dateKey
                            RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                .fill(item.isFuture ? Color.clear : heatmapTileColor(level: item.intensityLevel))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                        .strokeBorder(
                                            item.isToday
                                                ? (isDark ? Color.white.opacity(0.90) : primaryInk.opacity(0.75))
                                                : (isHovered ? accentInk : (item.isFuture ? hairline.opacity(0.7) : Color.clear)),
                                            lineWidth: item.isToday ? 1.3 : 0.9
                                        )
                                )
                                .frame(maxWidth: .infinity)
                                .frame(height: 17)
                                .contentShape(Rectangle())
                                .onHover { inside in
                                    guard !item.isFuture else { return }
                                    hoveredHeatmapKey = inside ? item.dateKey : (hoveredHeatmapKey == item.dateKey ? nil : hoveredHeatmapKey)
                                }
                        }
                    }
                }
            }

            Rectangle().fill(hairline).frame(height: 1).padding(.top, 2)

            HStack {
                if let key = hoveredHeatmapKey, let found = allItems.first(where: { $0.dateKey == key }) {
                    Text("\(found.fullDateLabel) · \(Self.formatNumber(found.count)) \(store.countMode.unitLabel)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(accentInk)
                        .monospacedDigit()
                } else {
                    Text("近 5 周活跃 \(activeDays) 天")
                        .font(.system(size: 10.5))
                        .foregroundStyle(secondaryInk)
                        .monospacedDigit()
                }

                Spacer()

                HStack(spacing: 3) {
                    Text("少").font(.system(size: 9.5)).foregroundStyle(tertiaryInk)
                    ForEach(0..<5, id: \.self) { level in
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(heatmapTileColor(level: level))
                            .frame(width: 8, height: 8)
                    }
                    Text("多").font(.system(size: 9.5)).foregroundStyle(tertiaryInk)
                }
            }
        }
    }

    private func heatmapTileColor(level: Int) -> Color {
        switch level {
        case 0: return isDark ? Color.white.opacity(0.075) : Color.black.opacity(0.055)
        case 1: return accentInk.opacity(isDark ? 0.30 : 0.25)
        case 2: return accentInk.opacity(isDark ? 0.54 : 0.48)
        case 3: return accentInk.opacity(isDark ? 0.80 : 0.75)
        default: return highlightInk
        }
    }

    // MARK: - Insights: 24-Hour Rhythm

    private var hourlyContent: some View {
        let hours = store.todayHourlyCounts()
        let maxVal = max(hours.max() ?? 0, 1)
        let peak = store.todayPeakHour()
        let barAreaHeight: CGFloat = 60

        return VStack(alignment: .leading, spacing: 7) {
            ZStack {
                if peak == nil {
                    Text("今日输入后显示 24 小时节律")
                        .font(.system(size: 11))
                        .foregroundStyle(secondaryInk)
                        .padding(.bottom, 8)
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
                                .fill(
                                    (isPeak || isHovered)
                                        ? AnyShapeStyle(LinearGradient(colors: [highlightInk, accentInk], startPoint: .top, endPoint: .bottom))
                                        : AnyShapeStyle(val > 0 ? accentInk.opacity(0.50) : mutedBarFill.opacity(0.65))
                                )
                                .frame(height: barH)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: barAreaHeight)
                        .contentShape(Rectangle())
                        .onHover { inside in
                            hoveredHour = inside ? hour : (hoveredHour == hour ? nil : hoveredHour)
                        }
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
            .foregroundStyle(tertiaryInk)
            .monospacedDigit()
        }
    }

    // MARK: - Lifetime collection

    @ViewBuilder
    private var frogDexView: some View {
        let unlocked = store.unlockedFrogTiers
        let next = FrogTier.allCases.first { !unlocked.contains($0.id) }
        let member = selectedMember ?? next ?? .god
        let lit = unlocked.contains(member.id)

        VStack(spacing: 0) {
            ZStack {
                Text("奶家人图鉴").font(.system(size: 14, weight: .semibold))
                HStack {
                    backButton { screen = .dashboard }
                    Spacer()
                    Text("\(unlocked.count) / \(FrogTier.allCases.count)")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(secondaryInk)
                }
            }

            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("累计 \(Self.formatNumber(store.lifetimeWords)) 字")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(secondaryInk)
                    Text(member.name)
                        .font(.system(size: 26, weight: .bold))
                    Text(lit ? member.quip : "还差 \(Self.formatNumber(max(0, member.collectionThreshold - store.lifetimeWords))) 字点亮")
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if !lit {
                        Capsule().fill(hairline).frame(width: 124, height: 4)
                            .overlay(alignment: .leading) {
                                Capsule().fill(accentInk)
                                    .frame(width: 124 * min(1, CGFloat(store.lifetimeWords) / CGFloat(member.collectionThreshold)))
                            }
                            .padding(.top, 5)
                    }
                }
                .frame(width: 153, alignment: .leading)
                FamilyPortrait(tier: member, size: 151, lit: lit)
            }
            .frame(height: 151)
            .clipped()
            .padding(.top, 12)
        }
        .frame(maxWidth: .infinity)
        .background { PortraitLight(tier: member).padding([.horizontal, .top], -14) }
        .overlay(alignment: .bottom) {
            Rectangle().fill(hairline).frame(height: 1).padding(.horizontal, -14)
        }

        VStack(spacing: 5) {
            ForEach(Array(stride(from: 0, to: FrogTier.allCases.count, by: 4)), id: \.self) { start in
                HStack(spacing: 6) {
                    ForEach(Array(FrogTier.allCases.dropFirst(start).prefix(4))) { tier in
                        collectionTile(tier, lit: unlocked.contains(tier.id), selected: tier == member)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)

        Text("按累计字数点亮，跨月保留。今日合成单独计算。")
            .font(.system(size: 10.5))
            .foregroundStyle(secondaryInk)
            .frame(maxWidth: .infinity)
    }

    private func collectionTile(_ tier: FrogTier, lit: Bool, selected: Bool) -> some View {
        let tile = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return Button {
            selectedMember = tier
        } label: {
            VStack(spacing: 1) {
                MilkFrogView(tier: tier, size: 46, isUnlocked: lit)
                    .overlay {
                        if !lit {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(secondaryInk)
                        }
                    }
                Text(tier.name)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(lit ? primaryInk : secondaryInk)
                Text("\(tier.collectionLabel) 字")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(secondaryInk)
            }
            .frame(width: 73, height: 88)
            .background {
                if selected {
                    tile.fill(hairline).liquidGlassControl(in: tile, isDark: isDark, interactive: false)
                }
            }
            .contentShape(tile)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(tier.name)，累计 \(tier.collectionThreshold) 字，\(lit ? "已点亮" : "未点亮")")
    }

    // MARK: - Subview: Minimal Settings

    private var settingsView: some View {
        VStack(alignment: .leading, spacing: 11) {
            ZStack {
                Text("设置")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(primaryInk)
                    .frame(maxWidth: .infinity)

                HStack {
                    backButton {
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                            screen = .dashboard
                            showResetConfirmation = false
                        }
                    }
                    Spacer()
                }
            }

            // Group 1: Display & Counting
            VStack(spacing: 0) {
                HStack {
                    Text("状态栏图标")
                        .font(.system(size: 12))
                        .foregroundStyle(primaryInk)
                    Spacer()
                    glassSegmentedControl(
                        options: StatusBarStyle.allCases,
                        selection: $store.statusBarStyle,
                        titleFor: { $0.displayName },
                        width: 146,
                        height: 24,
                        fontSize: 10.5
                    )
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)

                Rectangle().fill(hairline).frame(height: 1).padding(.leading, 12)

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("统计口径")
                            .font(.system(size: 12))
                            .foregroundStyle(primaryInk)
                        Text(store.countMode.descriptionText)
                            .font(.system(size: 10))
                            .foregroundStyle(secondaryInk)
                    }
                    Spacer()
                    glassSegmentedControl(
                        options: CountMode.allCases,
                        selection: $store.countMode,
                        titleFor: { $0.displayName },
                        width: 108,
                        height: 24,
                        fontSize: 11
                    )
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                Rectangle().fill(hairline).frame(height: 1).padding(.leading, 12)

                HStack {
                    Text("拼音估算")
                        .font(.system(size: 12))
                        .foregroundStyle(primaryInk)
                    Spacer()
                    glassSegmentedControl(
                        options: PinyinMode.allCases,
                        selection: $store.pinyinMode,
                        titleFor: { $0.displayName },
                        width: 108,
                        height: 24,
                        fontSize: 11
                    )
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
            }
            .liquidSoftSurface(cornerRadius: 16, isDark: isDark)

            // Group 2: System & Data
            VStack(spacing: 0) {
                HStack {
                    Text("开机自动启动")
                        .font(.system(size: 12))
                        .foregroundStyle(primaryInk)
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

                Rectangle().fill(hairline).frame(height: 1).padding(.leading, 12)

                Button {
                    onExportCSV()
                } label: {
                    HStack {
                        Text("导出历史数据 (CSV)")
                            .font(.system(size: 12))
                            .foregroundStyle(primaryInk)
                        Spacer()
                        Image(systemName: "arrow.down.doc")
                            .font(.system(size: 11.5))
                            .foregroundStyle(secondaryInk)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Rectangle().fill(hairline).frame(height: 1).padding(.leading, 12)

                HStack(spacing: 6) {
                    if showResetConfirmation {
                        Text("确认清零今日？")
                            .font(.system(size: 11.5))
                            .foregroundStyle(secondaryInk)
                        Spacer()
                        Button {
                            store.resetToday()
                            showResetConfirmation = false
                            showToast("已清零今日数据")
                        } label: {
                            Text("清零")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(Color(red: 0.90, green: 0.28, blue: 0.28))
                                )
                        }
                        .buttonStyle(.plain)

                        Button {
                            showResetConfirmation = false
                        } label: {
                            Text("取消")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(secondaryInk)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.06))
                                )
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button {
                            showResetConfirmation = true
                        } label: {
                            HStack {
                                Text("清零今日数据")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Color(red: 0.94, green: 0.36, blue: 0.36))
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
            .liquidSoftSurface(cornerRadius: 16, isDark: isDark)

            // Quit action button cleanly tucked in Settings
            Button {
                onQuit()
            } label: {
                Text("退出应用")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(secondaryInk)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7.5)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .liquidGlassControl(in: Capsule(), isDark: isDark, interactive: true)
        }
    }

    // MARK: - Shared Glass Controls

    private func backButton(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(primaryInk)
                Text("返回")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(primaryInk)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .liquidGlassControl(in: Capsule(), isDark: isDark, interactive: true)
    }

    private func glassSegmentedControl<T: Hashable & Identifiable>(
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
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.82)) {
                        selection.wrappedValue = option
                    }
                } label: {
                    Text(titleFor(option))
                        .font(.system(size: fontSize, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? primaryInk : secondaryInk)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(isDark ? Color.white.opacity(0.20) : Color.white.opacity(0.92))
                                    .shadow(
                                        color: Color.black.opacity(isDark ? 0.24 : 0.08),
                                        radius: 2,
                                        x: 0,
                                        y: 0.5
                                    )
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2.5)
        .frame(width: width, height: height)
        .liquidGlassControl(in: Capsule(), isDark: isDark, interactive: false)
    }

    // MARK: - Formatting

    private static func formatNumber(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}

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
    @State private var squishedFrogID: String?
    @State private var activeFrogQuip: String?
    @State private var toastMessage: String?

    init(
        store: StatsStore,
        onRequestAccessibility: @escaping () -> Void,
        onShareCard: @escaping () -> Bool = { false },
        onExportCSV: @escaping () -> Void = {},
        onQuit: @escaping () -> Void,
        initialScreen: PopoverScreen = .dashboard,
        initialInsightsTab: InsightsTab = .apps,
        initialTrendSubMode: TrendSubMode = .sevenDays,
        initialAppScope: AppScope = .today,
        initialShowAllApps: Bool = false,
        initialShowResetConfirmation: Bool = false,
        initialHoveredDayKey: String? = nil,
        initialHoveredHour: Int? = nil,
        initialActiveFrogQuip: String? = nil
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
        _activeFrogQuip = State(initialValue: initialActiveFrogQuip)
    }

    // MARK: - Harmonious Botanical + Liquid Glass Ink Tokens

    private var isDark: Bool { colorScheme == .dark }

    private var primaryInk: Color {
        isDark ? Color.white.opacity(0.94) : Color.black.opacity(0.88)
    }

    private var secondaryInk: Color {
        isDark ? Color.white.opacity(0.58) : Color.black.opacity(0.52)
    }

    private var tertiaryInk: Color {
        isDark ? Color.white.opacity(0.38) : Color.black.opacity(0.34)
    }

    private var frogGreen: Color {
        isDark ? Color(red: 0.44, green: 0.86, blue: 0.50) : Color(red: 0.20, green: 0.66, blue: 0.32)
    }

    private var frogGold: Color {
        isDark ? Color(red: 0.99, green: 0.81, blue: 0.36) : Color(red: 0.86, green: 0.61, blue: 0.12)
    }

    private var warmOrange: Color {
        Color(red: 0.95, green: 0.49, blue: 0.12)
    }

    private var hairline: Color {
        isDark ? Color.white.opacity(0.085) : Color.black.opacity(0.065)
    }

    private var mutedBarFill: Color {
        isDark ? Color.white.opacity(0.18) : Color.black.opacity(0.10)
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
                        .foregroundStyle(frogGreen)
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
        .frame(width: 332)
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

    // MARK: - Dashboard (Less is More)

    @ViewBuilder
    private var dashboardView: some View {
        heroStrip

        if !store.hasAccessibilityPermission {
            permissionBanner
        }

        frogPondCard

        insightsSection
    }

    // MARK: - Top Hero Strip (Zero Redundant Chrome)

    private var heroMetaLine: Text {
        let base = Text("中文 \(Self.formatNumber(store.todayStats.cjkChars))  ·  英文 \(Self.formatNumber(store.todayStats.englishWords))  ·  击键 \(Self.formatNumber(store.todayStats.keystrokes))")
            .foregroundColor(secondaryInk)
        if store.currentWPM > 0 {
            return base
                + Text("  ·  ").foregroundColor(tertiaryInk)
                + Text("\(store.currentWPM)/分").foregroundColor(frogGreen).fontWeight(.semibold)
        }
        return base
    }

    private var heroStrip: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(Self.formatNumber(store.todayPrimaryCount))
                        .font(.system(size: 42, weight: .bold, design: .rounded))
                        .foregroundStyle(primaryInk)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)

                    Text(store.countMode.unitLabel)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(secondaryInk)

                    if let pct = store.deltaVsYesterdayPercent {
                        let sign = pct > 0 ? "+" : ""
                        let tintColor = pct >= 0 ? frogGreen : secondaryInk
                        Text("\(sign)\(pct)%")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(tintColor)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill(tintColor.opacity(isDark ? 0.17 : 0.12))
                            )
                            .offset(y: -2)
                    }
                }

                heroMetaLine
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: 4)

            AdaptiveGlassContainer(spacing: 6) {
                HStack(spacing: 6) {
                    glassIconButton(systemName: "square.and.arrow.up", helpText: "复制今日奶蛙战报") {
                        if onShareCard() {
                            showToast("已复制奶蛙战报")
                        }
                    }

                    glassIconButton(systemName: "gearshape", helpText: "设置") {
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                            screen = .settings
                        }
                    }
                }
            }
            .padding(.top, 2)
        }
        .padding(.horizontal, 2)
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
        .liquidGlassControl(in: Circle(), isDark: isDark, interactive: true)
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

    // MARK: - Centerpiece: 「合成大奶蛙」Liquid Glass Pond

    private var frogPondCard: some View {
        let pond = pondState
        let unlockedCount = store.unlockedFrogTiers.count

        return VStack(spacing: 0) {
            // Top whisper bar inside pond
            HStack(alignment: .center) {
                if let top = pond.highestTier {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(top.badgeColor)
                            .frame(width: 6, height: 6)
                        Text(top.name)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(primaryInk)
                        Text("Lv.\(top.rawValue)")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(secondaryInk)
                    }
                } else {
                    Text("奶蛙池")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(secondaryInk)
                }

                Spacer()

                Button {
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                        screen = .frogDex
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text("图鉴 \(unlockedCount)/\(FrogTier.allCases.count)")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(secondaryInk)
                            .monospacedDigit()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundStyle(secondaryInk)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .liquidGlassControl(in: Capsule(), isDark: isDark, interactive: true)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)

            // Pond Stage (Soft-Clay Frogs)
            ZStack(alignment: .top) {
                if let quip = activeFrogQuip {
                    Text(quip)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(primaryInk)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .liquidGlassControl(in: Capsule(), isDark: isDark, interactive: false)
                        .offset(y: -7)
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                        .zIndex(10)
                }

                if pond.frogs.isEmpty {
                    VStack(spacing: 6) {
                        MilkFrogView(tier: .babyFrog, size: 48, isUnlocked: false)
                        Text("静待第一只奶蛙冒头")
                            .font(.system(size: 10.5))
                            .foregroundStyle(secondaryInk)
                    }
                    .frame(height: 82)
                    .frame(maxWidth: .infinity)
                } else {
                    let arranged = arrangeFrogsForStage(pond.frogs)
                    HStack(alignment: .bottom, spacing: arranged.count >= 4 ? 4 : 10) {
                        Spacer(minLength: 0)
                        ForEach(arranged) { item in
                            let displaySize = scaledPondSize(for: item.tier, totalCount: arranged.count)
                            Button {
                                triggerSquish(for: item)
                            } label: {
                                ZStack(alignment: .topTrailing) {
                                    MilkFrogView(
                                        tier: item.tier,
                                        size: displaySize,
                                        isUnlocked: true,
                                        isSquished: squishedFrogID == item.id
                                    )

                                    if item.tier == .god && pond.kingOverflowCount > 0 {
                                        Text("×\(pond.kingOverflowCount + 1)")
                                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                            .foregroundStyle(Color.white)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(Capsule().fill(warmOrange))
                                            .offset(x: 4, y: 2)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .help("\(item.tier.name)（Lv.\(item.tier.rawValue)）· 点击捏一捏")
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(height: 82, alignment: .bottom)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 4)
                }
            }
            .padding(.top, 2)

            // Bottom next-merge progress strip
            VStack(spacing: 5) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.065))

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [frogGold, frogGreen],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(4, geo.size.width * pond.unitProgressRatio))
                    }
                }
                .frame(height: 3.5)

                HStack {
                    Text(pond.nextHintText)
                        .font(.system(size: 10))
                        .foregroundStyle(secondaryInk)
                        .monospacedDigit()
                        .lineLimit(1)
                    Spacer()
                    Text("\(pond.progressInUnit)/\(FrogPondState.unitStep)")
                        .font(.system(size: 9.5, weight: .medium, design: .rounded))
                        .foregroundStyle(tertiaryInk)
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .padding(.bottom, 10)
        }
        .background {
            ZStack {
                LinearGradient(
                    colors: [
                        frogGreen.opacity(isDark ? 0.11 : 0.08),
                        frogGold.opacity(isDark ? 0.06 : 0.05)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                if !pond.frogs.isEmpty {
                    Ellipse()
                        .fill(frogGreen.opacity(isDark ? 0.10 : 0.08))
                        .frame(width: 230, height: 30)
                        .blur(radius: 14)
                        .offset(y: 28)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .liquidSoftSurface(cornerRadius: 20, isDark: isDark)
    }

    private func arrangeFrogsForStage(_ sortedDescending: [PondFrogInstance]) -> [PondFrogInstance] {
        guard sortedDescending.count >= 3 else { return sortedDescending }
        var arranged: [PondFrogInstance] = []
        for (idx, item) in sortedDescending.enumerated() {
            if idx == 0 {
                arranged.append(item)
            } else if idx % 2 == 1 {
                arranged.append(item)
            } else {
                arranged.insert(item, at: 0)
            }
        }
        return arranged
    }

    private func scaledPondSize(for tier: FrogTier, totalCount: Int) -> CGFloat {
        let base = tier.pondDiameter
        if totalCount >= 5 { return base * 0.80 }
        if totalCount == 4 { return base * 0.88 }
        return base
    }

    private func triggerSquish(for item: PondFrogInstance) {
        squishedFrogID = item.id
        let message = "\(item.tier.name)：\(item.tier.quip)"
        withAnimation(.spring(response: 0.25, dampingFraction: 0.72)) {
            activeFrogQuip = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            if squishedFrogID == item.id {
                squishedFrogID = nil
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation(.easeOut(duration: 0.2)) {
                if activeFrogQuip == message {
                    activeFrogQuip = nil
                }
            }
        }
    }

    // MARK: - Bottom Insights Section

    private var insightsSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .center) {
                glassSegmentedControl(
                    options: InsightsTab.allCases,
                    selection: $insightsTab,
                    titleFor: { $0.displayName },
                    width: 144,
                    height: 26,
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
                            .foregroundStyle(frogGreen)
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
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .liquidSoftSurface(cornerRadius: 18, isDark: isDark)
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
        let maxAppCount = max(items.first?.count ?? 0, 1)

        return VStack(spacing: 7) {
            if items.isEmpty {
                Text("开始输入后自动统计各应用字数")
                    .font(.system(size: 11))
                    .foregroundStyle(secondaryInk)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            } else {
                ForEach(Array(visibleItems.enumerated()), id: \.element.id) { index, item in
                    let ratio = max(0.03, min(1.0, Double(item.count) / Double(maxAppCount)))
                    let percentText = "\(Int((item.share * 100).rounded()))%"
                    let isHovered = hoveredAppID == item.id

                    HStack(alignment: .center, spacing: 9) {
                        if let nsImage = AppIconCache.icon(forBundleID: item.bundleID) {
                            Image(nsImage: nsImage)
                                .resizable()
                                .interpolation(.high)
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 20, height: 20)
                                .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                        } else {
                            let initial = item.name.first.map { String($0).uppercased() } ?? "A"
                            ZStack {
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(frogGreen.opacity(isDark ? 0.22 : 0.14))
                                Text(initial)
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(frogGreen)
                            }
                            .frame(width: 20, height: 20)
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
            return AnyShapeStyle(LinearGradient(colors: [frogGreen, frogGold], startPoint: .leading, endPoint: .trailing))
        case 1:
            return AnyShapeStyle(frogGreen.opacity(0.72))
        case 2:
            return AnyShapeStyle(frogGold.opacity(0.70))
        default:
            return AnyShapeStyle(mutedBarFill)
        }
    }

    // MARK: - Insights: 7-Day Bar Chart

    private var sevenDaysContent: some View {
        let items = recentItems
        let maxCount = max(items.map(\.count).max() ?? 0, 1)
        let barAreaHeight: CGFloat = 60
        let avgRatio = CGFloat(sevenDayAverage) / CGFloat(maxCount)

        return VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .bottom) {
                if sevenDayAverage == 0 {
                    Text("开始输入后显示近 7 天趋势")
                        .font(.system(size: 11))
                        .foregroundStyle(secondaryInk)
                        .padding(.bottom, 34)
                        .allowsHitTesting(false)
                } else {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        Path { path in
                            path.move(to: CGPoint(x: 0, y: 0.5))
                            path.addLine(to: CGPoint(x: 280, y: 0.5))
                        }
                        .stroke(
                            isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.10),
                            style: StrokeStyle(lineWidth: 1, dash: [3, 3])
                        )
                        .frame(height: 1)
                        .padding(.bottom, max(2, min(barAreaHeight - 2, avgRatio * barAreaHeight)) + 23)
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
                                .foregroundStyle((item.isToday || isHovered) ? frogGreen : secondaryInk)
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .frame(height: 13)

                            Spacer(minLength: 4).frame(height: 4)

                            ZStack(alignment: .bottom) {
                                Color.clear
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(
                                        item.isToday
                                            ? AnyShapeStyle(LinearGradient(colors: [frogGreen, frogGold], startPoint: .top, endPoint: .bottom))
                                            : AnyShapeStyle(isHovered ? frogGreen.opacity(0.65) : mutedBarFill)
                                    )
                                    .frame(height: barHeight)
                            }
                            .frame(height: barAreaHeight)

                            Spacer(minLength: 5).frame(height: 5)

                            Group {
                                if item.isToday {
                                    Text(item.label)
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .foregroundStyle(Color.white)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1.5)
                                        .background(Capsule().fill(frogGreen))
                                } else {
                                    Text(item.label)
                                        .font(.system(size: 10, weight: isHovered ? .semibold : .regular))
                                        .foregroundStyle(isHovered ? primaryInk : secondaryInk)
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

            Rectangle().fill(hairline).frame(height: 1)

            HStack {
                if let key = hoveredDayKey, let found = items.first(where: { $0.dateKey == key }) {
                    Text("\(found.fullDateLabel) · \(Self.formatNumber(found.count)) \(store.countMode.unitLabel)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(frogGreen)
                        .monospacedDigit()
                } else {
                    Text("合计 \(Self.formatNumber(sevenDayTotal)) · 日均 \(Self.formatNumber(sevenDayAverage))")
                        .font(.system(size: 10.5))
                        .foregroundStyle(secondaryInk)
                        .monospacedDigit()
                }
                Spacer()
                if store.currentStreakDays >= 2 {
                    Text("连续 \(store.currentStreakDays) 天")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(frogGold)
                        .monospacedDigit()
                }
            }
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
                                                : (isHovered ? frogGreen : (item.isFuture ? hairline.opacity(0.7) : Color.clear)),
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
                        .foregroundStyle(frogGreen)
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
        case 1: return frogGreen.opacity(isDark ? 0.30 : 0.25)
        case 2: return frogGreen.opacity(isDark ? 0.54 : 0.48)
        case 3: return frogGreen.opacity(isDark ? 0.80 : 0.75)
        default: return frogGold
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
                                        ? AnyShapeStyle(LinearGradient(colors: [frogGold, frogGreen], startPoint: .top, endPoint: .bottom))
                                        : AnyShapeStyle(val > 0 ? frogGreen.opacity(0.50) : mutedBarFill.opacity(0.65))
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

    // MARK: - Subview: 软陶奶蛙图鉴 (Frog Dex)

    private var frogDexView: some View {
        let unlocked = store.unlockedFrogTiers
        let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

        return VStack(alignment: .leading, spacing: 11) {
            ZStack {
                Text("奶家人图鉴")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(primaryInk)
                    .frame(maxWidth: .infinity)

                HStack {
                    backButton {
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                            screen = .dashboard
                        }
                    }
                    Spacer()
                    Text("\(unlocked.count)/\(FrogTier.allCases.count)")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(secondaryInk)
                        .monospacedDigit()
                }
            }

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(FrogTier.allCases) { tier in
                    let isUnlocked = unlocked.contains(tier.rawValue)
                    let dexID = "dex-\(tier.rawValue)"

                    Button {
                        guard isUnlocked else { return }
                        squishedFrogID = dexID
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                            if squishedFrogID == dexID { squishedFrogID = nil }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            MilkFrogView(
                                tier: tier,
                                size: 42,
                                isUnlocked: isUnlocked,
                                isSquished: squishedFrogID == dexID
                            )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(isUnlocked ? tier.name : "???")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(isUnlocked ? primaryInk : secondaryInk)
                                    .lineLimit(1)

                                Text("Lv.\(tier.rawValue) · \(tier.thresholdLabel)字")
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(secondaryInk)
                                    .monospacedDigit()
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .liquidSoftSurface(
                            cornerRadius: 13,
                            isDark: isDark,
                            tint: isUnlocked ? tier.badgeColor.opacity(isDark ? 0.10 : 0.06) : nil
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            Text("每敲满 50 字召唤 1 只小奶蛙，相同奶家人自动两两合并进化")
                .font(.system(size: 10))
                .foregroundStyle(secondaryInk)
                .frame(maxWidth: .infinity, alignment: .center)
        }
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

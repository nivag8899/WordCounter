import Foundation
import Combine
import AppKit

enum CountMode: String, Codable, CaseIterable, Identifiable {
    case words
    case characters

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .words: return "字数"
        case .characters: return "字符"
        }
    }

    var unitLabel: String {
        switch self {
        case .words: return "字"
        case .characters: return "字符"
        }
    }

    var descriptionText: String {
        switch self {
        case .words: return "中文按字 + 英文按词"
        case .characters: return "中英文及标点总字符"
        }
    }
}

enum StatusBarStyle: String, Codable, CaseIterable, Identifiable {
    case frogAndCount
    case iconAndCount
    case minimal

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .frogAndCount: return "奶蛙"
        case .iconAndCount: return "经典"
        case .minimal: return "极简"
        }
    }

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        switch raw {
        case "frogAndCount", "ringAndCount":
            self = .frogAndCount
        case "iconAndCount":
            self = .iconAndCount
        case "minimal":
            self = .minimal
        default:
            self = .frogAndCount
        }
    }
}

struct AppWordStats: Codable, Equatable {
    var name: String
    var cjkChars: Int = 0
    var englishWords: Int = 0
    var englishChars: Int = 0
    var otherChars: Int = 0
    var keystrokes: Int = 0

    func count(for mode: CountMode) -> Int {
        switch mode {
        case .words:
            return cjkChars + englishWords
        case .characters:
            return cjkChars + englishChars + otherChars
        }
    }
}

struct DayStats: Codable, Equatable {
    var cjkChars: Int = 0
    var englishWords: Int = 0
    var englishChars: Int = 0
    var otherChars: Int = 0
    var keystrokes: Int = 0
    var apps: [String: AppWordStats] = [:]
    var hourlyWords: [Int] = Array(repeating: 0, count: 24)
    var hourlyChars: [Int] = Array(repeating: 0, count: 24)

    enum CodingKeys: String, CodingKey {
        case cjkChars, englishWords, englishChars, otherChars, keystrokes, apps, hourlyWords, hourlyChars
    }

    init(
        cjkChars: Int = 0,
        englishWords: Int = 0,
        englishChars: Int = 0,
        otherChars: Int = 0,
        keystrokes: Int = 0,
        apps: [String: AppWordStats] = [:],
        hourlyWords: [Int] = Array(repeating: 0, count: 24),
        hourlyChars: [Int] = Array(repeating: 0, count: 24)
    ) {
        self.cjkChars = cjkChars
        self.englishWords = englishWords
        self.englishChars = englishChars
        self.otherChars = otherChars
        self.keystrokes = keystrokes
        self.apps = apps
        self.hourlyWords = Self.normalizeHourly(hourlyWords)
        self.hourlyChars = Self.normalizeHourly(hourlyChars)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        cjkChars = try container.decodeIfPresent(Int.self, forKey: .cjkChars) ?? 0
        englishWords = try container.decodeIfPresent(Int.self, forKey: .englishWords) ?? 0
        englishChars = try container.decodeIfPresent(Int.self, forKey: .englishChars) ?? 0
        otherChars = try container.decodeIfPresent(Int.self, forKey: .otherChars) ?? 0
        keystrokes = try container.decodeIfPresent(Int.self, forKey: .keystrokes) ?? 0
        apps = try container.decodeIfPresent([String: AppWordStats].self, forKey: .apps) ?? [:]
        hourlyWords = Self.normalizeHourly(try container.decodeIfPresent([Int].self, forKey: .hourlyWords))
        hourlyChars = Self.normalizeHourly(try container.decodeIfPresent([Int].self, forKey: .hourlyChars))
    }

    private static func normalizeHourly(_ array: [Int]?) -> [Int] {
        guard let array else { return Array(repeating: 0, count: 24) }
        if array.count == 24 { return array }
        var normalized = Array(repeating: 0, count: 24)
        for i in 0..<min(24, array.count) {
            normalized[i] = max(0, array[i])
        }
        return normalized
    }

    func count(for mode: CountMode) -> Int {
        switch mode {
        case .words:
            return cjkChars + englishWords
        case .characters:
            return cjkChars + englishChars + otherChars
        }
    }

    func hourly(for mode: CountMode) -> [Int] {
        switch mode {
        case .words:
            return hourlyWords
        case .characters:
            return hourlyChars
        }
    }
}

struct AppRankItem: Identifiable, Equatable {
    var id: String { bundleID }
    let bundleID: String
    let name: String
    let count: Int
    let cjkChars: Int
    let englishWords: Int
    let keystrokes: Int
    let share: Double
}

struct PersistedData: Codable {
    var days: [String: DayStats] = [:]
    var countMode: CountMode = .words
    var pinyinMode: PinyinMode = .quanpin
    var statusBarStyle: StatusBarStyle = .frogAndCount
    // Keep pre-cumulative awards intact for older versions of the app.
    var unlockedFrogTiers: [Int] = []
    var collectedFamily: [Int] = []

    enum CodingKeys: String, CodingKey {
        case days, countMode, pinyinMode, statusBarStyle, unlockedFrogTiers, collectedFamily
    }

    init(
        days: [String: DayStats] = [:],
        countMode: CountMode = .words,
        pinyinMode: PinyinMode = .quanpin,
        statusBarStyle: StatusBarStyle = .frogAndCount,
        unlockedFrogTiers: [Int] = [],
        collectedFamily: [Int] = []
    ) {
        self.days = days
        self.countMode = countMode
        self.pinyinMode = pinyinMode
        self.statusBarStyle = statusBarStyle
        self.unlockedFrogTiers = unlockedFrogTiers
        self.collectedFamily = collectedFamily
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        days = try container.decodeIfPresent([String: DayStats].self, forKey: .days) ?? [:]
        countMode = try container.decodeIfPresent(CountMode.self, forKey: .countMode) ?? .words
        pinyinMode = try container.decodeIfPresent(PinyinMode.self, forKey: .pinyinMode) ?? .quanpin
        statusBarStyle = try container.decodeIfPresent(StatusBarStyle.self, forKey: .statusBarStyle) ?? .frogAndCount
        unlockedFrogTiers = try container.decodeIfPresent([Int].self, forKey: .unlockedFrogTiers) ?? []
        collectedFamily = try container.decodeIfPresent([Int].self, forKey: .collectedFamily) ?? []
    }
}

struct DayChartItem: Identifiable, Equatable {
    var id: String { dateKey }
    let dateKey: String
    let label: String
    let fullDateLabel: String
    let count: Int
    let isToday: Bool
}

struct HeatmapDayItem: Identifiable, Equatable {
    var id: String { dateKey }
    let dateKey: String
    let fullDateLabel: String
    let count: Int
    let intensityLevel: Int
    let isToday: Bool
    let isFuture: Bool
}

private struct SpeedSample {
    let timestamp: Date
    let words: Int
    let chars: Int
}

@MainActor
final class StatsStore: ObservableObject {
    @Published private(set) var todayStats: DayStats = DayStats()
    @Published private(set) var days: [String: DayStats] = [:]
    private var legacyFrogTiers: [Int] = []
    @Published private(set) var lifetimeWords = 0
    @Published private(set) var unlockedFrogTiers: Set<Int> = []
    @Published var countMode: CountMode = .words {
        didSet {
            if countMode != oldValue {
                recomputeCurrentWPM()
                markDirtyAndScheduleSave()
            }
        }
    }
    @Published var pinyinMode: PinyinMode = .quanpin {
        didSet {
            if pinyinMode != oldValue {
                markDirtyAndScheduleSave()
            }
        }
    }
    @Published var statusBarStyle: StatusBarStyle = .frogAndCount {
        didSet {
            if statusBarStyle != oldValue {
                markDirtyAndScheduleSave()
            }
        }
    }
    @Published var hasAccessibilityPermission: Bool = false
    @Published var launchAtLogin: Bool = false
    @Published private(set) var currentDateKey: String
    @Published var currentWPM: Int = 0

    private let storageURL: URL
    private let launchAgentURL: URL?
    private let nowProvider: () -> Date
    private var isDirty: Bool = false
    private var saveWorkItem: DispatchWorkItem?
    private var dayCheckTimer: Timer?
    private var speedDecayTimer: Timer?
    private var dayObserver: NSObjectProtocol?
    private var speedSamples: [SpeedSample] = []

    private static let keyFormatter: DateFormatter = {
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone.current
        df.dateFormat = "yyyy-MM-dd"
        return df
    }()

    private static let shortDayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "E"
        return df
    }()

    private static let fullDayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "M月d日"
        return df
    }()

    nonisolated static var defaultStorageURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport
            .appendingPathComponent("WordCounter", isDirectory: true)
            .appendingPathComponent("stats.json", isDirectory: false)
    }

    nonisolated static var defaultLaunchAgentURL: URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("LaunchAgents", isDirectory: true)
            .appendingPathComponent("com.nivag8899.wordcounter.plist", isDirectory: false)
    }

    init(
        storageURL: URL = StatsStore.defaultStorageURL,
        launchAgentURL: URL? = StatsStore.defaultLaunchAgentURL,
        nowProvider: @escaping () -> Date = { Date() },
        observeSystemDayChanges: Bool = true,
        initialDays: [String: DayStats]? = nil
    ) {
        self.storageURL = storageURL
        self.launchAgentURL = launchAgentURL
        self.nowProvider = nowProvider
        self.currentDateKey = Self.keyFormatter.string(from: nowProvider())

        if let initialDays {
            self.days = initialDays
        } else {
            loadFromDisk()
        }
        self.todayStats = days[currentDateKey] ?? DayStats()
        lifetimeWords = days.values.reduce(0) { $0 + $1.count(for: .words) }
        refreshCollection()

        if let launchAgentURL {
            self.launchAtLogin = FileManager.default.fileExists(atPath: launchAgentURL.path)
        }

        if observeSystemDayChanges {
            dayObserver = NotificationCenter.default.addObserver(
                forName: Notification.Name.NSCalendarDayChanged,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.ensureTodayKeyIsCurrent()
                }
            }

            dayCheckTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    self?.ensureTodayKeyIsCurrent()
                }
            }

            speedDecayTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    self?.recomputeCurrentWPM()
                }
            }
        }
    }

    deinit {
        dayCheckTimer?.invalidate()
        speedDecayTimer?.invalidate()
        if let dayObserver {
            NotificationCenter.default.removeObserver(dayObserver)
        }
    }

    // MARK: - Derived Metrics & Frog Pond

    var todayPrimaryCount: Int {
        todayStats.count(for: countMode)
    }

    var todayPondState: FrogPondState {
        FrogPondState.compute(wordCount: todayPrimaryCount)
    }

    var yesterdayPrimaryCount: Int {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: nowProvider())
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else {
            return 0
        }
        let key = Self.keyFormatter.string(from: yesterday)
        return (days[key] ?? DayStats()).count(for: countMode)
    }

    var deltaVsYesterdayPercent: Int? {
        let yesterdayCount = yesterdayPrimaryCount
        guard yesterdayCount > 0 else { return nil }
        return Int(((Double(todayPrimaryCount - yesterdayCount) / Double(yesterdayCount)) * 100.0).rounded())
    }

    var currentStreakDays: Int {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: nowProvider())
        var streak = 0
        var offset = 0

        let todayKey = Self.keyFormatter.string(from: today)
        let todayCount = (days[todayKey] ?? DayStats()).count(for: countMode)
        if todayCount == 0 {
            offset = 1
        }

        while offset < 3650 {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { break }
            let key = Self.keyFormatter.string(from: date)
            let count = (days[key] ?? DayStats()).count(for: countMode)
            if count > 0 {
                streak += 1
                offset += 1
            } else {
                break
            }
        }
        return streak
    }

    var todayDisplayDateString: String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "M月d日 EEEE"
        return df.string(from: nowProvider())
    }

    func todayHourlyCounts() -> [Int] {
        ensureTodayKeyIsCurrent()
        return todayStats.hourly(for: countMode)
    }

    func todayPeakHour() -> (hour: Int, count: Int)? {
        let hours = todayHourlyCounts()
        var bestHour = -1
        var bestCount = 0
        for (h, c) in hours.enumerated() {
            if c > bestCount {
                bestCount = c
                bestHour = h
            }
        }
        guard bestHour >= 0, bestCount > 0 else { return nil }
        return (bestHour, bestCount)
    }

    func todayActiveHoursCount() -> Int {
        todayHourlyCounts().filter { $0 > 0 }.count
    }

    func ensureTodayKeyIsCurrent() {
        let newKey = Self.keyFormatter.string(from: nowProvider())
        guard newKey != currentDateKey else { return }
        currentDateKey = newKey
        todayStats = days[newKey] ?? DayStats()
    }

    private func refreshCollection() {
        let earned = FrogTier.collected(totalWords: lifetimeWords)
        if !earned.isSubset(of: unlockedFrogTiers) {
            unlockedFrogTiers.formUnion(earned)
        }
    }

    // MARK: - Recording

    func record(
        cjkChars: Int = 0,
        englishWords: Int = 0,
        englishChars: Int = 0,
        otherChars: Int = 0,
        keystrokes: Int = 0,
        appBundleID: String? = nil,
        appName: String? = nil
    ) {
        ensureTodayKeyIsCurrent()
        let now = nowProvider()
        var stats = days[currentDateKey] ?? DayStats()
        stats.cjkChars += cjkChars
        stats.englishWords += englishWords
        stats.englishChars += englishChars
        stats.otherChars += otherChars
        stats.keystrokes += keystrokes

        let wordInc = cjkChars + englishWords
        let charInc = cjkChars + englishChars + otherChars
        if wordInc > 0 || charInc > 0 {
            let hour = Calendar.current.component(.hour, from: now)
            if hour >= 0 && hour < 24 {
                stats.hourlyWords[hour] += wordInc
                stats.hourlyChars[hour] += charInc
            }
            speedSamples.append(SpeedSample(timestamp: now, words: wordInc, chars: charInc))
            recomputeCurrentWPM()
        }

        let trimmedBundle = (appBundleID ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedName = (appName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let appKey = !trimmedBundle.isEmpty ? trimmedBundle : trimmedName
        if !appKey.isEmpty {
            let resolvedName = !trimmedName.isEmpty ? trimmedName : appKey
            var appStats = stats.apps[appKey] ?? AppWordStats(name: resolvedName)
            if !trimmedName.isEmpty {
                appStats.name = trimmedName
            }
            appStats.cjkChars += cjkChars
            appStats.englishWords += englishWords
            appStats.englishChars += englishChars
            appStats.otherChars += otherChars
            appStats.keystrokes += keystrokes
            stats.apps[appKey] = appStats
        }

        days[currentDateKey] = stats
        todayStats = stats

        if wordInc != 0 {
            lifetimeWords += wordInc
            refreshCollection()
        }

        markDirtyAndScheduleSave()
    }

    private func recomputeCurrentWPM() {
        let now = nowProvider()
        speedSamples.removeAll { now.timeIntervalSince($0.timestamp) > 60.0 }
        guard let last = speedSamples.last, now.timeIntervalSince(last.timestamp) <= 20.0 else {
            if currentWPM != 0 {
                currentWPM = 0
            }
            return
        }
        guard let first = speedSamples.first else {
            currentWPM = 0
            return
        }
        let totalUnits = speedSamples.reduce(0) { acc, sample in
            acc + (countMode == .words ? sample.words : sample.chars)
        }
        guard totalUnits > 0 else {
            currentWPM = 0
            return
        }
        let span = max(15.0, min(60.0, now.timeIntervalSince(first.timestamp)))
        currentWPM = Int((Double(totalUnits) / span * 60.0).rounded())
    }

    // MARK: - App & History Queries

    func todayAppBreakdown() -> [AppRankItem] {
        ensureTodayKeyIsCurrent()
        return buildAppBreakdown(from: [todayStats])
    }

    func recentDaysAppBreakdown(count: Int = 7) -> [AppRankItem] {
        ensureTodayKeyIsCurrent()
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: nowProvider())
        var matchedDays: [DayStats] = []
        for offset in stride(from: count - 1, through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let key = Self.keyFormatter.string(from: date)
            if let day = days[key] {
                matchedDays.append(day)
            }
        }
        return buildAppBreakdown(from: matchedDays)
    }

    private func buildAppBreakdown(from dayList: [DayStats]) -> [AppRankItem] {
        var aggregated: [String: AppWordStats] = [:]
        for day in dayList {
            for (bundleID, app) in day.apps {
                var existing = aggregated[bundleID] ?? AppWordStats(name: app.name)
                if !app.name.isEmpty {
                    existing.name = app.name
                }
                existing.cjkChars += app.cjkChars
                existing.englishWords += app.englishWords
                existing.englishChars += app.englishChars
                existing.otherChars += app.otherChars
                existing.keystrokes += app.keystrokes
                aggregated[bundleID] = existing
            }
        }

        let entries: [(bundleID: String, stats: AppWordStats, count: Int)] = aggregated.compactMap { bundleID, stats in
            let c = stats.count(for: countMode)
            guard c > 0 else { return nil }
            return (bundleID, stats, c)
        }

        let total = entries.reduce(0) { $0 + $1.count }
        return entries
            .sorted { lhs, rhs in
                if lhs.count != rhs.count {
                    return lhs.count > rhs.count
                }
                return lhs.stats.name.localizedCaseInsensitiveCompare(rhs.stats.name) == .orderedAscending
            }
            .map { item in
                AppRankItem(
                    bundleID: item.bundleID,
                    name: item.stats.name,
                    count: item.count,
                    cjkChars: item.stats.cjkChars,
                    englishWords: item.stats.englishWords,
                    keystrokes: item.stats.keystrokes,
                    share: total > 0 ? Double(item.count) / Double(total) : 0
                )
            }
    }

    func resetToday() {
        ensureTodayKeyIsCurrent()
        lifetimeWords -= todayStats.count(for: .words)
        let empty = DayStats()
        days[currentDateKey] = empty
        todayStats = empty
        speedSamples.removeAll()
        currentWPM = 0
        saveNow()
    }

    func recentDays(count: Int = 7) -> [DayChartItem] {
        ensureTodayKeyIsCurrent()
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: nowProvider())
        var items: [DayChartItem] = []

        for offset in stride(from: count - 1, through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let key = Self.keyFormatter.string(from: date)
            let isToday = (offset == 0)
            let stats = days[key] ?? DayStats()
            let label = isToday ? "今" : Self.shortWeekdayShort(date)
            let fullLabel = Self.fullDayFormatter.string(from: date)
            items.append(
                DayChartItem(
                    dateKey: key,
                    label: label,
                    fullDateLabel: fullLabel,
                    count: stats.count(for: countMode),
                    isToday: isToday
                )
            )
        }
        return items
    }

    /// Returns a `weeks` x 7 grid aligned Monday (column 0) through Sunday (column 6).
    func heatmapGrid(weeks: Int = 5) -> [[HeatmapDayItem]] {
        ensureTodayKeyIsCurrent()
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        let today = calendar.startOfDay(for: nowProvider())

        let rawWeekday = calendar.component(.weekday, from: today)
        let mondayBasedIndex = (rawWeekday + 5) % 7
        guard let currentMonday = calendar.date(byAdding: .day, value: -mondayBasedIndex, to: today),
              let gridStart = calendar.date(byAdding: .day, value: -(weeks - 1) * 7, to: currentMonday) else {
            return []
        }

        // First collect raw counts to normalize intensity organically without fake daily goals.
        var rawGrid: [[(key: String, fullLabel: String, count: Int, isToday: Bool, isFuture: Bool)]] = []
        var maxInGrid = 0
        for rowIdx in 0..<weeks {
            var row: [(String, String, Int, Bool, Bool)] = []
            for colIdx in 0..<7 {
                let dayOffset = rowIdx * 7 + colIdx
                guard let date = calendar.date(byAdding: .day, value: dayOffset, to: gridStart) else { continue }
                let key = Self.keyFormatter.string(from: date)
                let isFuture = date > today
                let isToday = calendar.isDate(date, inSameDayAs: today)
                let count = isFuture ? 0 : (days[key] ?? DayStats()).count(for: countMode)
                if count > maxInGrid { maxInGrid = count }
                row.append((key, Self.fullDayFormatter.string(from: date), count, isToday, isFuture))
            }
            rawGrid.append(row)
        }

        let referencePeak = max(maxInGrid, 400)
        return rawGrid.map { row in
            row.map { cell in
                let level: Int
                if cell.count <= 0 || cell.isFuture {
                    level = 0
                } else {
                    let ratio = Double(cell.count) / Double(referencePeak)
                    if ratio >= 0.80 {
                        level = 4
                    } else if ratio >= 0.50 {
                        level = 3
                    } else if ratio >= 0.22 {
                        level = 2
                    } else {
                        level = 1
                    }
                }
                return HeatmapDayItem(
                    dateKey: cell.key,
                    fullDateLabel: cell.fullLabel,
                    count: cell.count,
                    intensityLevel: level,
                    isToday: cell.isToday,
                    isFuture: cell.isFuture
                )
            }
        }
    }

    func exportCSV() -> String {
        ensureTodayKeyIsCurrent()
        var lines: [String] = ["日期,字数,字符数,中文汉字,英文单词,击键次数,最高奶蛙,主要应用"]
        let sortedKeys = days.keys.sorted()
        for key in sortedKeys {
            guard let stats = days[key] else { continue }
            let words = stats.count(for: .words)
            let frogName = FrogPondState.compute(wordCount: stats.count(for: countMode)).highestTier?.name ?? ""
            let topApp = buildAppBreakdown(from: [stats]).first?.name ?? ""
            let escapedApp = "\"\(topApp.replacingOccurrences(of: "\"", with: "\"\""))\""
            lines.append("\(key),\(words),\(stats.count(for: .characters)),\(stats.cjkChars),\(stats.englishWords),\(stats.keystrokes),\(frogName),\(escapedApp)")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private static func shortWeekdayShort(_ date: Date) -> String {
        let raw = shortDayFormatter.string(from: date)
        if raw.hasPrefix("周") && raw.count >= 2 {
            return String(raw.suffix(1))
        }
        if raw.hasPrefix("星期") && raw.count >= 3 {
            return String(raw.suffix(1))
        }
        return String(raw.prefix(2))
    }

    // MARK: - Launch Agent & Persistence

    func toggleLaunchAtLogin(_ enabled: Bool) {
        guard let launchAgentURL else {
            launchAtLogin = enabled
            return
        }
        let fm = FileManager.default
        if enabled {
            let executablePath = Bundle.main.executablePath ?? "/Applications/WordCounter.app/Contents/MacOS/WordCounter"
            let plist: [String: Any] = [
                "Label": "com.nivag8899.wordcounter",
                "ProgramArguments": [executablePath],
                "RunAtLoad": true,
                "KeepAlive": false
            ]
            do {
                try fm.createDirectory(at: launchAgentURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
                try data.write(to: launchAgentURL, options: .atomic)
                launchAtLogin = true
            } catch {
                launchAtLogin = fm.fileExists(atPath: launchAgentURL.path)
            }
        } else {
            try? fm.removeItem(at: launchAgentURL)
            launchAtLogin = fm.fileExists(atPath: launchAgentURL.path)
        }
    }

    func saveNow() {
        saveWorkItem?.cancel()
        saveWorkItem = nil
        persistToDisk()
    }

    private func markDirtyAndScheduleSave() {
        isDirty = true
        saveWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.persistToDisk()
        }
        saveWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0, execute: work)
    }

    private func loadFromDisk() {
        guard FileManager.default.fileExists(atPath: storageURL.path) else { return }
        do {
            let data = try Data(contentsOf: storageURL)
            let decoded = try JSONDecoder().decode(PersistedData.self, from: data)
            self.days = decoded.days
            self.countMode = decoded.countMode
            self.pinyinMode = decoded.pinyinMode
            self.statusBarStyle = decoded.statusBarStyle
            self.legacyFrogTiers = decoded.unlockedFrogTiers
            self.unlockedFrogTiers = Set(decoded.collectedFamily).intersection(FrogTier.allCases.map(\.rawValue))
        } catch {
            // Ignore corrupted/missing storage on boot and keep defaults.
        }
    }

    private func persistToDisk() {
        let payload = PersistedData(
            days: days,
            countMode: countMode,
            pinyinMode: pinyinMode,
            statusBarStyle: statusBarStyle,
            unlockedFrogTiers: legacyFrogTiers,
            collectedFamily: unlockedFrogTiers.sorted()
        )
        do {
            let dir = storageURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(payload)
            try data.write(to: storageURL, options: .atomic)
            isDirty = false
        } catch {
            // Best-effort persistence.
        }
    }
}

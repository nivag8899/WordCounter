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
    var dailyGoal: Int = 2000
    var accentTheme: AccentTheme = .indigo
    var statusBarStyle: StatusBarStyle = .ringAndCount

    enum CodingKeys: String, CodingKey {
        case days, countMode, pinyinMode, dailyGoal, accentTheme, statusBarStyle
    }

    init(
        days: [String: DayStats] = [:],
        countMode: CountMode = .words,
        pinyinMode: PinyinMode = .quanpin,
        dailyGoal: Int = 2000,
        accentTheme: AccentTheme = .indigo,
        statusBarStyle: StatusBarStyle = .ringAndCount
    ) {
        self.days = days
        self.countMode = countMode
        self.pinyinMode = pinyinMode
        self.dailyGoal = dailyGoal
        self.accentTheme = accentTheme
        self.statusBarStyle = statusBarStyle
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        days = try container.decodeIfPresent([String: DayStats].self, forKey: .days) ?? [:]
        countMode = try container.decodeIfPresent(CountMode.self, forKey: .countMode) ?? .words
        pinyinMode = try container.decodeIfPresent(PinyinMode.self, forKey: .pinyinMode) ?? .quanpin
        dailyGoal = max(500, min(50_000, try container.decodeIfPresent(Int.self, forKey: .dailyGoal) ?? 2000))
        accentTheme = try container.decodeIfPresent(AccentTheme.self, forKey: .accentTheme) ?? .indigo
        statusBarStyle = try container.decodeIfPresent(StatusBarStyle.self, forKey: .statusBarStyle) ?? .ringAndCount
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
    @Published var dailyGoal: Int = 2000 {
        didSet {
            let clamped = max(500, min(50_000, dailyGoal))
            if dailyGoal != clamped {
                dailyGoal = clamped
                return
            }
            if dailyGoal != oldValue {
                markDirtyAndScheduleSave()
            }
        }
    }
    @Published var accentTheme: AccentTheme = .indigo {
        didSet {
            if accentTheme != oldValue {
                markDirtyAndScheduleSave()
            }
        }
    }
    @Published var statusBarStyle: StatusBarStyle = .ringAndCount {
        didSet {
            if statusBarStyle != oldValue {
                markDirtyAndScheduleSave()
            }
        }
    }
    @Published var isPaused: Bool = false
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

    // MARK: - Derived Metrics

    var todayPrimaryCount: Int {
        todayStats.count(for: countMode)
    }

    var dailyGoalProgress: Double {
        Double(todayPrimaryCount) / Double(max(1, dailyGoal))
    }

    var isGoalAchieved: Bool {
        todayPrimaryCount >= dailyGoal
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
            // If user hasn't typed yet today, preserve streak through yesterday.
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

    /// Returns a `weeks` x 7 grid aligned Monday (column 0) through Sunday (column 6),
    /// with the last row being the current calendar week.
    func heatmapGrid(weeks: Int = 5) -> [[HeatmapDayItem]] {
        ensureTodayKeyIsCurrent()
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2 // Monday
        let today = calendar.startOfDay(for: nowProvider())

        // weekday: Sunday=1, Monday=2, ..., Saturday=7 -> Mon-based index 0...6
        let rawWeekday = calendar.component(.weekday, from: today)
        let mondayBasedIndex = (rawWeekday + 5) % 7
        guard let currentMonday = calendar.date(byAdding: .day, value: -mondayBasedIndex, to: today),
              let gridStart = calendar.date(byAdding: .day, value: -(weeks - 1) * 7, to: currentMonday) else {
            return []
        }

        let referencePeak = max(dailyGoal, 500)
        var rows: [[HeatmapDayItem]] = []

        for rowIdx in 0..<weeks {
            var row: [HeatmapDayItem] = []
            for colIdx in 0..<7 {
                let dayOffset = rowIdx * 7 + colIdx
                guard let date = calendar.date(byAdding: .day, value: dayOffset, to: gridStart) else { continue }
                let key = Self.keyFormatter.string(from: date)
                let isFuture = date > today
                let isToday = calendar.isDate(date, inSameDayAs: today)
                let count = isFuture ? 0 : (days[key] ?? DayStats()).count(for: countMode)
                let level: Int
                if count <= 0 || isFuture {
                    level = 0
                } else {
                    let ratio = Double(count) / Double(referencePeak)
                    if ratio >= 1.0 {
                        level = 4
                    } else if ratio >= 0.60 {
                        level = 3
                    } else if ratio >= 0.25 {
                        level = 2
                    } else {
                        level = 1
                    }
                }
                row.append(
                    HeatmapDayItem(
                        dateKey: key,
                        fullDateLabel: Self.fullDayFormatter.string(from: date),
                        count: count,
                        intensityLevel: level,
                        isToday: isToday,
                        isFuture: isFuture
                    )
                )
            }
            rows.append(row)
        }
        return rows
    }

    func exportCSV() -> String {
        ensureTodayKeyIsCurrent()
        var lines: [String] = ["日期,字数,字符数,中文汉字,英文单词,击键次数,主要应用"]
        let sortedKeys = days.keys.sorted()
        for key in sortedKeys {
            guard let stats = days[key] else { continue }
            let topApp = stats.apps.values
                .sorted { $0.count(for: .words) > $1.count(for: .words) }
                .first?.name ?? ""
            let escapedApp = "\"\(topApp.replacingOccurrences(of: "\"", with: "\"\""))\""
            lines.append("\(key),\(stats.count(for: .words)),\(stats.count(for: .characters)),\(stats.cjkChars),\(stats.englishWords),\(stats.keystrokes),\(escapedApp)")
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
            self.dailyGoal = decoded.dailyGoal
            self.accentTheme = decoded.accentTheme
            self.statusBarStyle = decoded.statusBarStyle
        } catch {
            // Ignore corrupted/missing storage on boot and keep defaults.
        }
    }

    private func persistToDisk() {
        let payload = PersistedData(
            days: days,
            countMode: countMode,
            pinyinMode: pinyinMode,
            dailyGoal: dailyGoal,
            accentTheme: accentTheme,
            statusBarStyle: statusBarStyle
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

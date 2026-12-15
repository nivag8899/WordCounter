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

    enum CodingKeys: String, CodingKey {
        case cjkChars, englishWords, englishChars, otherChars, keystrokes, apps
    }

    init(
        cjkChars: Int = 0,
        englishWords: Int = 0,
        englishChars: Int = 0,
        otherChars: Int = 0,
        keystrokes: Int = 0,
        apps: [String: AppWordStats] = [:]
    ) {
        self.cjkChars = cjkChars
        self.englishWords = englishWords
        self.englishChars = englishChars
        self.otherChars = otherChars
        self.keystrokes = keystrokes
        self.apps = apps
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        cjkChars = try container.decodeIfPresent(Int.self, forKey: .cjkChars) ?? 0
        englishWords = try container.decodeIfPresent(Int.self, forKey: .englishWords) ?? 0
        englishChars = try container.decodeIfPresent(Int.self, forKey: .englishChars) ?? 0
        otherChars = try container.decodeIfPresent(Int.self, forKey: .otherChars) ?? 0
        keystrokes = try container.decodeIfPresent(Int.self, forKey: .keystrokes) ?? 0
        apps = try container.decodeIfPresent([String: AppWordStats].self, forKey: .apps) ?? [:]
    }

    func count(for mode: CountMode) -> Int {
        switch mode {
        case .words:
            return cjkChars + englishWords
        case .characters:
            return cjkChars + englishChars + otherChars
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
}

struct DayChartItem: Identifiable, Equatable {
    var id: String { dateKey }
    let dateKey: String
    let label: String
    let fullDateLabel: String
    let count: Int
    let isToday: Bool
}

@MainActor
final class StatsStore: ObservableObject {
    @Published private(set) var todayStats: DayStats = DayStats()
    @Published private(set) var days: [String: DayStats] = [:]
    @Published var countMode: CountMode = .words {
        didSet {
            if countMode != oldValue {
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
    @Published var isPaused: Bool = false
    @Published var hasAccessibilityPermission: Bool = false
    @Published var launchAtLogin: Bool = false
    @Published private(set) var currentDateKey: String

    private let storageURL: URL
    private let launchAgentURL: URL?
    private let nowProvider: () -> Date
    private var isDirty: Bool = false
    private var saveWorkItem: DispatchWorkItem?
    private var dayCheckTimer: Timer?
    private var dayObserver: NSObjectProtocol?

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
        }
    }

    deinit {
        dayCheckTimer?.invalidate()
        if let dayObserver {
            NotificationCenter.default.removeObserver(dayObserver)
        }
    }

    var todayPrimaryCount: Int {
        todayStats.count(for: countMode)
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

    var todayDisplayDateString: String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "M月d日 EEEE"
        return df.string(from: nowProvider())
    }

    func ensureTodayKeyIsCurrent() {
        let newKey = Self.keyFormatter.string(from: nowProvider())
        guard newKey != currentDateKey else { return }
        currentDateKey = newKey
        todayStats = days[newKey] ?? DayStats()
    }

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
        var stats = days[currentDateKey] ?? DayStats()
        stats.cjkChars += cjkChars
        stats.englishWords += englishWords
        stats.englishChars += englishChars
        stats.otherChars += otherChars
        stats.keystrokes += keystrokes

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
        } catch {
            // Ignore corrupted/missing storage on boot and keep defaults.
        }
    }

    private func persistToDisk() {
        let payload = PersistedData(days: days, countMode: countMode, pinyinMode: pinyinMode)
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

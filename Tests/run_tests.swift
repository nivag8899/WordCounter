import Foundation

func assertEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String, file: StaticString = #file, line: UInt = #line) {
    if actual != expected {
        fputs("FAIL [\(file):\(line)] \(message): expected \(expected), got \(actual)\n", stderr)
        exit(1)
    }
}

func assertTrue(_ condition: Bool, _ message: String, file: StaticString = #file, line: UInt = #line) {
    if !condition {
        fputs("FAIL [\(file):\(line)] \(message)\n", stderr)
        exit(1)
    }
}

@MainActor
func runAllTests() {
    // 1. PinyinEstimator tests
    assertEqual(PinyinEstimator.estimateHanziCount("", mode: .quanpin), 0, "Empty string -> 0")
    assertEqual(PinyinEstimator.estimateHanziCount("123!", mode: .quanpin), 0, "Non-letters -> 0")
    assertEqual(PinyinEstimator.estimateHanziCount("nihao", mode: .quanpin), 2, "nihao -> 2")
    assertEqual(PinyinEstimator.estimateHanziCount("zhongguo", mode: .quanpin), 2, "zhongguo -> 2")
    assertEqual(PinyinEstimator.estimateHanziCount("tiananmen", mode: .quanpin), 3, "tiananmen -> 3")
    assertEqual(PinyinEstimator.estimateHanziCount("xianzai", mode: .quanpin), 2, "xianzai -> 2")
    assertEqual(PinyinEstimator.estimateHanziCount("nh", mode: .quanpin), 2, "nh jianpin -> 2")
    assertEqual(PinyinEstimator.estimateHanziCount("zhg", mode: .quanpin), 2, "zhg jianpin -> 2")
    assertEqual(PinyinEstimator.estimateHanziCount("wo", mode: .quanpin), 1, "wo -> 1")
    assertEqual(PinyinEstimator.estimateHanziCount("niha", mode: .shuangpin), 2, "shuangpin 4 keys -> 2")
    assertEqual(PinyinEstimator.estimateHanziCount("n", mode: .shuangpin), 1, "shuangpin 1 key -> 1")
    assertEqual(PinyinEstimator.estimateHanziCount("abcde", mode: .shuangpin), 3, "shuangpin 5 keys -> 3")

    // 2. TextDeltaAnalyzer tests
    let exactCJK = TextDeltaAnalyzer.analyzeCommittedDelta("你好世界", imeActive: true, commitKeyWasReturn: false)
    assertEqual(exactCJK.cjkChars, 4, "exact CJK count")
    assertEqual(exactCJK.englishWords, 0, "no English words")
    assertEqual(exactCJK.remainingPreedit, "", "no remaining preedit")
    assertEqual(exactCJK.consumedPrefixLength, 4, "consumed prefix length")

    let partial = TextDeltaAnalyzer.analyzeCommittedDelta("我想chi", imeActive: true, commitKeyWasReturn: false)
    assertEqual(partial.cjkChars, 2, "partial commit CJK count")
    assertEqual(partial.consumedPrefixLength, 2, "partial consumed prefix length")
    assertEqual(partial.remainingPreedit, "chi", "partial remaining preedit")

    let purePreedit = TextDeltaAnalyzer.analyzeCommittedDelta("ni'hao", imeActive: true, commitKeyWasReturn: false)
    assertEqual(purePreedit.cjkChars, 0, "pure preedit cjkChars")
    assertEqual(purePreedit.consumedPrefixLength, 0, "pure preedit consumedPrefixLength")
    assertEqual(purePreedit.remainingPreedit, "nihao", "pure preedit remainingPreedit")

    let englishSentence = TextDeltaAnalyzer.analyzeCommittedDelta("Hello, world! 42", imeActive: false, commitKeyWasReturn: true)
    assertEqual(englishSentence.cjkChars, 0, "english sentence cjkChars")
    assertEqual(englishSentence.englishWords, 3, "english sentence words")
    assertEqual(englishSentence.englishChars, 12, "english sentence chars")
    assertEqual(englishSentence.otherChars, 2, "english sentence punctuation")

    let cjkPunct = TextDeltaAnalyzer.analyzeCommittedDelta("你好，世界！", imeActive: true, commitKeyWasReturn: true)
    assertEqual(cjkPunct.cjkChars, 4, "CJK with punctuation cjkChars")
    assertEqual(cjkPunct.otherChars, 2, "CJK punctuation count")

    // 3. StatsStore v2 tests (per-app, hourly, streak, heatmap, goal/theme persistence, CSV)
    let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("WordCounterTests-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let storeURL = tempDir.appendingPathComponent("stats.json")
    var mockNow = Date(timeIntervalSince1970: 1_765_800_000)

    do {
        let store = StatsStore(
            storageURL: storeURL,
            launchAgentURL: nil,
            nowProvider: { mockNow },
            observeSystemDayChanges: false
        )

        store.dailyGoal = 3000
        store.accentTheme = .emerald
        store.statusBarStyle = .minimal

        store.record(
            cjkChars: 10,
            englishWords: 3,
            englishChars: 15,
            otherChars: 2,
            keystrokes: 30,
            appBundleID: "com.apple.Notes",
            appName: "Notes"
        )
        store.record(
            cjkChars: 5,
            englishWords: 2,
            englishChars: 10,
            otherChars: 0,
            keystrokes: 15,
            appBundleID: "com.apple.Terminal",
            appName: "Terminal"
        )

        assertEqual(store.todayPrimaryCount, 20, "words mode = cjk(15) + englishWords(5)")
        assertEqual(store.currentStreakDays, 1, "streak 1 day")
        assertEqual(store.todayActiveHoursCount(), 1, "1 active hour")
        assertEqual(store.todayPeakHour()?.count, 20, "peak hour count = 20")

        let todayApps = store.todayAppBreakdown()
        assertEqual(todayApps.count, 2, "today app count")
        assertEqual(todayApps[0].bundleID, "com.apple.Notes", "Notes ranked first")
        assertEqual(todayApps[0].count, 13, "Notes words count")
        assertEqual(todayApps[1].bundleID, "com.apple.Terminal", "Terminal ranked second")
        assertEqual(todayApps[1].count, 7, "Terminal words count")
        assertTrue(abs(todayApps[0].share - (13.0 / 20.0)) < 0.001, "Notes share")

        let heatmap = store.heatmapGrid(weeks: 5)
        assertEqual(heatmap.count, 5, "heatmap 5 rows")
        assertEqual(heatmap[0].count, 7, "heatmap 7 cols")
        let todayCells = heatmap.flatMap { $0 }.filter { $0.isToday }
        assertEqual(todayCells.count, 1, "exactly 1 today cell in heatmap")
        assertEqual(todayCells[0].count, 20, "today cell count in heatmap")

        let csv = store.exportCSV()
        assertTrue(csv.contains("日期,字数,字符数"), "CSV header")
        assertTrue(csv.contains("\"Notes\""), "CSV top app")

        store.countMode = .characters
        assertEqual(store.todayPrimaryCount, 42, "characters mode = cjk(15) + englishChars(25) + otherChars(2)")
        assertEqual(store.todayPeakHour()?.count, 42, "peak hour count in char mode")

        store.countMode = .words
        store.pinyinMode = .shuangpin
        store.saveNow()
    }

    // Reload from disk and verify persistence + midnight rollover + 2-day streak
    do {
        let reloaded = StatsStore(
            storageURL: storeURL,
            launchAgentURL: nil,
            nowProvider: { mockNow },
            observeSystemDayChanges: false
        )
        assertEqual(reloaded.todayStats.cjkChars, 15, "reloaded cjkChars")
        assertEqual(reloaded.todayStats.englishWords, 5, "reloaded englishWords")
        assertEqual(reloaded.dailyGoal, 3000, "reloaded dailyGoal")
        assertEqual(reloaded.accentTheme, .emerald, "reloaded accentTheme")
        assertEqual(reloaded.statusBarStyle, .minimal, "reloaded statusBarStyle")
        assertEqual(reloaded.pinyinMode, .shuangpin, "reloaded pinyinMode")

        // Advance time by 1 day -> midnight rollover
        mockNow = mockNow.addingTimeInterval(86_400)
        reloaded.ensureTodayKeyIsCurrent()
        assertEqual(reloaded.todayStats, DayStats(), "rolled over to fresh day")
        assertEqual(reloaded.currentStreakDays, 1, "streak preserved from yesterday while today is 0")

        reloaded.record(
            cjkChars: 10,
            englishWords: 0,
            englishChars: 0,
            otherChars: 0,
            keystrokes: 20,
            appBundleID: "com.apple.Terminal",
            appName: "Terminal"
        )
        assertEqual(reloaded.currentStreakDays, 2, "2-day streak after typing on day 2")
        let weekApps = reloaded.recentDaysAppBreakdown(count: 7)
        assertEqual(weekApps.count, 2, "7-day aggregated apps count")
        assertEqual(weekApps[0].bundleID, "com.apple.Terminal", "Terminal leads 7-day total (7+10=17 vs 13)")
        assertEqual(weekApps[0].count, 17, "Terminal 7-day total count")
        assertEqual(reloaded.yesterdayPrimaryCount, 20, "yesterdayPrimaryCount")

        reloaded.resetToday()
        assertEqual(reloaded.todayPrimaryCount, 0, "resetToday clears today count")
    }

    // 4. Backward-compatibility test: v1 stats.json without hourly/goal/theme/statusBarStyle
    do {
        let legacyURL = tempDir.appendingPathComponent("legacy_v1_stats.json")
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone.current
        df.dateFormat = "yyyy-MM-dd"
        let todayKey = df.string(from: mockNow)

        let legacyJSON = """
        {
          "countMode": "words",
          "pinyinMode": "quanpin",
          "days": {
            "\(todayKey)": {
              "cjkChars": 42,
              "englishWords": 8,
              "englishChars": 35,
              "otherChars": 4,
              "keystrokes": 99
            }
          }
        }
        """
        try! legacyJSON.data(using: .utf8)!.write(to: legacyURL)
        let legacyStore = StatsStore(
            storageURL: legacyURL,
            launchAgentURL: nil,
            nowProvider: { mockNow },
            observeSystemDayChanges: false
        )
        assertEqual(legacyStore.todayPrimaryCount, 50, "legacy JSON loaded today count")
        assertEqual(legacyStore.dailyGoal, 2000, "legacy defaults dailyGoal to 2000")
        assertEqual(legacyStore.accentTheme, .indigo, "legacy defaults accentTheme to indigo")
        assertEqual(legacyStore.statusBarStyle, .ringAndCount, "legacy defaults statusBarStyle to ringAndCount")
        assertEqual(legacyStore.todayHourlyCounts().count, 24, "legacy defaults hourly to 24 zeros")
    }

    print("All WordCounter v1.1.0 unit tests passed!")
}

@main
struct TestRunner {
    static func main() {
        runAllTests()
    }
}

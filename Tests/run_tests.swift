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
    assertEqual(PinyinEstimator.estimateHanziCount("", mode: .quanpin), 0, "Empty -> 0")
    assertEqual(PinyinEstimator.estimateHanziCount("nihao", mode: .quanpin), 2, "nihao -> 2")
    assertEqual(PinyinEstimator.estimateHanziCount("zhongguo", mode: .quanpin), 2, "zhongguo -> 2")
    assertEqual(PinyinEstimator.estimateHanziCount("tiananmen", mode: .quanpin), 3, "tiananmen -> 3")
    assertEqual(PinyinEstimator.estimateHanziCount("nh", mode: .quanpin), 2, "nh -> 2")
    assertEqual(PinyinEstimator.estimateHanziCount("niha", mode: .shuangpin), 2, "shuangpin -> 2")

    // 2. TextDeltaAnalyzer tests
    let exactCJK = TextDeltaAnalyzer.analyzeCommittedDelta("你好世界", imeActive: true, commitKeyWasReturn: false)
    assertEqual(exactCJK.cjkChars, 4, "exact CJK")
    let partial = TextDeltaAnalyzer.analyzeCommittedDelta("我想chi", imeActive: true, commitKeyWasReturn: false)
    assertEqual(partial.cjkChars, 2, "partial CJK")
    assertEqual(partial.remainingPreedit, "chi", "partial preedit")

    // 3. FrogPondState binary merge tests (奶家人!)
    let pond0 = FrogPondState.compute(wordCount: 0)
    assertEqual(pond0.frogs.count, 0, "0 words -> empty pond")
    assertEqual(pond0.wordsToNextSpawn, 50, "0 words -> 50 to first babyFrog")
    assertEqual(pond0.nextMergedTier, .babyFrog, "0 words -> next is babyFrog")

    let pond50 = FrogPondState.compute(wordCount: 50)
    assertEqual(pond50.frogs.map(\.tier), [.babyFrog], "50 words -> 1 babyFrog")
    assertEqual(pond50.nextMergedTier, .powder, "50 words -> next 50 merges into powder")

    let pond100 = FrogPondState.compute(wordCount: 100)
    assertEqual(pond100.frogs.map(\.tier), [.powder], "100 words -> 2 babyFrog merged into 1 powder")

    let pond150 = FrogPondState.compute(wordCount: 150)
    assertEqual(pond150.frogs.map(\.tier), [.powder, .babyFrog], "150 words -> powder + babyFrog")
    assertEqual(pond150.nextMergedTier, .chick, "150 words -> next 50 triggers chain merge to chick")
    assertTrue(pond150.isChainMerge, "150 -> 200 is a chain merge")

    let pond2486 = FrogPondState.compute(wordCount: 2486)
    // 2486 / 50 = 49 = 32 (Lv.6 god) + 16 (Lv.5 angel) + 1 (Lv.1 babyFrog)
    assertEqual(pond2486.frogs.map(\.tier), [.god, .angel, .babyFrog], "2486 -> god + angel + babyFrog")
    assertEqual(pond2486.highestTier, .god, "2486 highest is god")
    assertEqual(pond2486.wordsToNextSpawn, 14, "2486 -> 14 words to 2500")
    assertEqual(pond2486.nextMergedTier, .powder, "49 -> 50 merges babyFrog+babyFrog into powder")

    let pondDoubleGod = FrogPondState.compute(wordCount: 3400)
    // 3400 / 50 = 68 = 2*32 + 4 -> god (x2) + chick
    assertEqual(pondDoubleGod.frogs.map(\.tier), [.god, .chick], "3400 -> god + chick")
    assertEqual(pondDoubleGod.kingOverflowCount, 1, "3400 -> 2 gods (overflow 1)")

    let unlocked500 = FrogPondState.unlockedTiers(forPeakWordCount: 500)
    assertEqual(unlocked500, [1, 2, 3, 4], "500 unlocks Lv.1..Lv.4")

    // 4. StatsStore tests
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

        store.record(
            cjkChars: 180,
            englishWords: 30,
            englishChars: 150,
            otherChars: 10,
            keystrokes: 420,
            appBundleID: "com.apple.Notes",
            appName: "Notes"
        )
        assertEqual(store.todayPrimaryCount, 210, "210 words")
        assertEqual(store.todayPondState.highestTier, .chick, "210 words -> chick Lv.3")
        assertEqual(store.unlockedFrogTiers, [1, 2, 3], "unlocked Lv.1..Lv.3")

        let csv = store.exportCSV()
        assertTrue(csv.contains("最高奶蛙"), "CSV includes frog column")
        assertTrue(csv.contains("奶鸡"), "CSV includes chick name")

        store.statusBarStyle = .minimal
        store.saveNow()
    }

    do {
        let reloaded = StatsStore(
            storageURL: storeURL,
            launchAgentURL: nil,
            nowProvider: { mockNow },
            observeSystemDayChanges: false
        )
        assertEqual(reloaded.statusBarStyle, .minimal, "persisted statusBarStyle")
        assertEqual(reloaded.unlockedFrogTiers, [1, 2, 3], "persisted unlockedFrogTiers")

        mockNow = mockNow.addingTimeInterval(86_400)
        reloaded.ensureTodayKeyIsCurrent()
        assertEqual(reloaded.todayPrimaryCount, 0, "new day resets today count")
        assertEqual(reloaded.unlockedFrogTiers, [1, 2, 3], "unlocked frogs persist across midnight")
    }

    // Legacy stats.json migration test
    do {
        let legacyURL = tempDir.appendingPathComponent("legacy.json")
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
          "dailyGoal": 3000,
          "accentTheme": "indigo",
          "statusBarStyle": "ringAndCount",
          "days": {
            "\(todayKey)": {
              "cjkChars": 420,
              "englishWords": 80,
              "englishChars": 350,
              "otherChars": 20,
              "keystrokes": 900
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
        assertEqual(legacyStore.todayPrimaryCount, 500, "legacy loaded 500 words")
        assertEqual(legacyStore.statusBarStyle, .frogAndCount, "legacy ringAndCount migrates to frogAndCount")
        assertEqual(legacyStore.unlockedFrogTiers, [1, 2, 3, 4], "legacy 500 words backfills Lv.1..Lv.4")
    }

    print("All WordCounter 奶家人 unit tests passed!")
}

@main
struct TestRunner {
    static func main() {
        runAllTests()
    }
}

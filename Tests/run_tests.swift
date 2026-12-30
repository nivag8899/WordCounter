import AppKit
import CryptoKit
import Foundation

private func fail(_ message: String, file: StaticString = #file, line: UInt = #line) -> Never {
    fputs("FAIL [\(file):\(line)] \(message)\n", stderr)
    exit(1)
}

func assertEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String, file: StaticString = #file, line: UInt = #line) {
    if actual != expected {
        fail("\(message): expected \(expected), got \(actual)", file: file, line: line)
    }
}

func assertTrue(_ condition: Bool, _ message: String, file: StaticString = #file, line: UInt = #line) {
    if !condition {
        fail(message, file: file, line: line)
    }
}

private func testInput() {
    assertEqual(PinyinEstimator.estimateHanziCount("", mode: .quanpin), 0, "Empty -> 0")
    assertEqual(PinyinEstimator.estimateHanziCount("nihao", mode: .quanpin), 2, "nihao -> 2")
    assertEqual(PinyinEstimator.estimateHanziCount("zhongguo", mode: .quanpin), 2, "zhongguo -> 2")
    assertEqual(PinyinEstimator.estimateHanziCount("tiananmen", mode: .quanpin), 3, "tiananmen -> 3")
    assertEqual(PinyinEstimator.estimateHanziCount("nh", mode: .quanpin), 2, "nh -> 2")
    assertEqual(PinyinEstimator.estimateHanziCount("niha", mode: .shuangpin), 2, "shuangpin -> 2")

    let exactCJK = TextDeltaAnalyzer.analyzeCommittedDelta("你好世界", imeActive: true, commitKeyWasReturn: false)
    assertEqual(exactCJK.cjkChars, 4, "exact CJK")
    let partial = TextDeltaAnalyzer.analyzeCommittedDelta("我想chi", imeActive: true, commitKeyWasReturn: false)
    assertEqual(partial.cjkChars, 2, "partial CJK")
    assertEqual(partial.remainingPreedit, "chi", "partial preedit")
    assertEqual(partial.englishWords, 0, "uncommitted letters do not count")
    let mixed = TextDeltaAnalyzer.analyzeCommittedDelta("你好，Hello world", imeActive: true, commitKeyWasReturn: true)
    assertEqual(mixed, TextContribution(cjkChars: 2, englishWords: 2, englishChars: 10, otherChars: 1,
                                       consumedPrefixLength: 14), "Return commits the trailing English word")
}

// Explicit gallery order. The persisted IDs of the six original members must stay stable.
private let family: [(tier: FrogTier, id: Int, name: String, asset: String, total: Int)] = [
    (.babyFrog,  1, "小奶蛙", "fam-01-cacf4573",    500),
    (.bean,      7, "奶豆",   "fam-06-d3d910e9",  2_000),
    (.powder,    2, "奶粉",   "fam-04-a89db901",  5_000),
    (.egg,       8, "奶蛋",   "fam-02-1129e7f1",  9_000),
    (.chick,     3, "奶鸡",   "fam-09-944fd7ec", 14_000),
    (.mouse,     9, "奶鼠",   "fam-03-76e07cb5", 20_000),
    (.milkyFrog, 4, "奶蛙",   "fam-00-42d724a9", 28_000),
    (.cat,      10, "奶猫",   "fam-11-336879ba", 38_000),
    (.angel,     5, "奶天使", "fam-15-4da30746", 50_000),
    (.fish,     11, "奶鱼",   "fam-12-7037f469", 64_000),
    (.god,       6, "奶神",   "fam-14-29938d38", 80_000)
]

@MainActor
private func testGallery() throws {
    assertEqual(FrogTier.allCases, family.map(\.tier), "gallery order")
    assertEqual(FrogTier.mergeTiers, [.babyFrog, .powder, .chick, .milkyFrog, .angel, .god], "merge order")
    var portraits = Set<Data>()
    var originals = SHA256()
    for (tier, id, name, asset, _) in family {
        assertEqual(tier.id, id, "\(tier) identifier")
        assertEqual(FrogTier(rawValue: id), tier, "persisted ID \(id)")
        assertEqual(tier.isVisitor, id > 6, "\(tier) visitor status")
        assertEqual(tier.name, name, "\(tier) name")
        assertEqual(tier.assetName, asset, "\(tier) portrait")
        let url = URL(fileURLWithPath: "Resources/Frogs/\(asset).webp")
        originals.update(data: try Data(contentsOf: url))
        guard let image = FrogAssetLoader.image(named: tier.assetName),
              let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let pixels = cg.dataProvider?.data as Data? else {
            fail("could not decode \(asset).webp through FrogAssetLoader")
        }
        assertEqual([cg.width, cg.height], [512, 512], "\(asset) resolution")
        assertTrue(portraits.insert(pixels).inserted, "duplicate decoded portrait for \(tier)")
    }
    // SHA-256 of the eleven original WebP files concatenated in gallery order.
    let digest = originals.finalize().map { String(format: "%02x", $0) }.joined()
    assertEqual(digest, "473bc1b6158526f609071d7126e374bc3f8386defa96b1f040def57c77ab618f", "gallery originals")
}

private func testDailyMerges() {
    let milestones: [(count: Int, members: [FrogTier])] = [
        (250, [.babyFrog]),
        (375, [.bean, .babyFrog]),
        (500, [.powder]),
        (750, [.egg, .powder, .babyFrog]),
        (1_000, [.chick]),
        (1_500, [.mouse, .chick, .powder]),
        (2_000, [.milkyFrog]),
        (3_000, [.cat, .milkyFrog, .chick]),
        (4_000, [.angel]),
        (6_000, [.fish, .angel, .milkyFrog]),
        (8_000, [.god])
    ]
    assertEqual(FrogPondState.unitStep, 250, "daily merge unit")
    let empty = FrogPondState.compute(wordCount: 0)
    assertEqual(empty.frogs, [], "empty day")
    assertEqual(empty.wordsToNext, 250, "first encounter")
    assertEqual(empty.progress, 0, "starting progress")
    assertEqual(FrogPondState.compute(wordCount: .min), empty, "clamp negative input")
    for (i, milestone) in milestones.enumerated() {
        let (count, members) = milestone
        let tier = family[i].tier
        assertEqual(tier.dailyThreshold, count, "\(tier) daily threshold")
        let before = FrogPondState.compute(wordCount: count - 1)
        assertEqual(before.highestTier, i == 0 ? nil : family[i - 1].tier, "leader before \(count)")
        assertEqual(before.nextTier, tier, "next member at \(count - 1)")
        assertEqual(before.wordsToNext, 1, "distance at \(count - 1)")
        let action = tier == .babyFrog || tier.isVisitor ? "遇见" : "合成"
        assertTrue(before.hint(unit: "字符").hasSuffix("字符\(action)\(tier.name)"), "hint before \(count)")

        let at = FrogPondState.compute(wordCount: count)
        assertEqual(at.frogs, members, "merges and non-consuming visitors at \(count)")
        assertEqual(at.highestTier, tier, "leader at \(count)")
        assertEqual(at.progress, 0, "reset progress at \(count)")
        assertEqual(at.godCount, count == 8_000 ? 1 : 0, "god count at \(count)")
    }
    let almost = FrogPondState.compute(wordCount: 7_999)
    assertEqual(almost.frogs, [.fish, .angel, .milkyFrog, .chick, .powder, .babyFrog], "before final merge")
    assertEqual(almost.progress, 1_999.0 / 2_000, "visitor progress")
    let repeated = FrogPondState.compute(wordCount: 17_250)
    assertEqual(repeated.frogs, [.god, .chick, .babyFrog], "collapse repeated gods, keep remainder")
    assertEqual(repeated.godCount, 2, "two gods")
    assertEqual(repeated.nextTier, nil, "no new tiers after god")
    assertEqual(repeated.wordsToNext, 6_750, "next repeat")
    assertEqual(repeated.progress, 1_250.0 / 8_000, "progress toward third god")
    let maxDay = FrogPondState.compute(wordCount: .max)
    assertEqual(maxDay.highestTier, .god, "maximum input")
    assertEqual(maxDay.godCount, Int.max / 8_000, "maximum god count")
    assertEqual(maxDay.wordsToNext, 8_000 - Int.max % 8_000, "distance at Int.max")
    assertTrue((0..<1).contains(maxDay.progress), "finite progress at Int.max")
}

// Every store, including reloads, uses an isolated file, a fake local clock and no launch agent.
@MainActor
private final class Fixture {
    let url: URL
    private let calendar = Calendar(identifier: .gregorian)
    private var now: Date

    init(_ dir: URL, _ file: String) {
        url = dir.appendingPathComponent(file)
        now = calendar.date(from: DateComponents(year: 2025, month: 1, day: 31, hour: 12))!
    }

    func advance() {
        now = calendar.date(byAdding: .day, value: 1, to: now)!
    }

    func load() -> StatsStore {
        StatsStore(storageURL: url, launchAgentURL: nil, nowProvider: { self.now },
                   observeSystemDayChanges: false)
    }
}

@MainActor
private func testCollection(in dir: URL) {
    let fixture = Fixture(dir, "thresholds.json")
    let store = fixture.load()
    var earned = Set<Int>()
    var previous = 0
    assertEqual(FrogTier.collected(totalWords: .min), [], "negative lifetime total")
    for member in family {
        let total = member.total
        assertEqual(member.tier.collectionThreshold, total, "\(member.name) threshold")
        store.record(cjkChars: total - previous - 1)
        assertEqual(store.unlockedFrogTiers, earned, "store just below \(total)")
        assertEqual(FrogTier.collected(totalWords: total - 1), earned, "collection just below \(total)")
        store.record(englishWords: 1, englishChars: 5)
        earned.insert(member.id)
        assertEqual(store.lifetimeWords, total, "combined total at \(total)")
        assertEqual(FrogTier.collected(totalWords: total), earned, "collection at \(total)")
        assertEqual(store.unlockedFrogTiers, earned, "store at \(total)")
        previous = total
        fixture.advance()
    }
    assertEqual(FrogTier.collected(totalWords: .max), earned, "maximum lifetime total")
    store.saveNow()
    let reloaded = fixture.load()
    assertEqual(reloaded.lifetimeWords, 80_000, "cumulative total after reload")
    assertEqual(reloaded.unlockedFrogTiers, earned, "all eleven after reload")
}

@MainActor
private func testStatsAndCSV(in dir: URL) {
    let fixture = Fixture(dir, "daily.json")
    let store = fixture.load()
    store.record(cjkChars: 180, englishWords: 30, englishChars: 150, otherChars: 10, keystrokes: 420,
                 appBundleID: "test.editor", appName: "A, \"B\"")
    assertEqual(store.todayPrimaryCount, 210, "Chinese plus English words")
    assertEqual(store.todayPondState.highestTier, nil, "no member below 250")
    store.record(cjkChars: 40, keystrokes: 80, appBundleID: "test.other", appName: "Other")
    assertEqual(store.todayPondState.highestTier, .babyFrog, "daily encounter")
    assertEqual(store.unlockedFrogTiers, [], "daily encounter does not unlock the collection")
    store.countMode = .characters
    assertEqual(store.todayPrimaryCount, 380, "Chinese, English letters and punctuation")
    assertEqual(store.todayPondState.highestTier, .bean, "visitor in character mode")
    assertEqual(store.todayAppBreakdown().map(\.count), [340, 40], "app counts in character mode")
    assertEqual(store.todayPeakHour()?.count, 380, "hourly character count")
    assertEqual(store.lifetimeWords, 250, "mode switch leaves lifetime words unchanged")
    store.statusBarStyle = .minimal
    store.pinyinMode = .shuangpin
    store.saveNow()

    fixture.advance()
    store.ensureTodayKeyIsCurrent()
    assertEqual(store.todayStats, DayStats(), "new day resets daily stats")
    assertEqual(store.todayPondState.frogs, [], "new day resets encounters")
    assertEqual(store.yesterdayPrimaryCount, 380, "yesterday across month boundary")
    assertEqual(store.lifetimeWords, 250, "carry over January")
    store.record(cjkChars: 200, englishWords: 49, englishChars: 300, otherChars: 15, keystrokes: 600,
                 appBundleID: "test.editor", appName: "Editor")
    assertEqual(store.lifetimeWords, 499, "exclude English characters, punctuation and keystrokes")
    assertEqual(store.unlockedFrogTiers, [], "515 characters today cannot unlock the first member")
    store.record(englishWords: 1, englishChars: 5, keystrokes: 6, appBundleID: "test.editor")
    assertEqual(store.lifetimeWords, 500, "first unlock spans two days")
    assertEqual(store.unlockedFrogTiers, [1], "first permanent award")
    assertEqual(store.todayPondState.highestTier, .powder, "520 characters today")

    let header = "日期,字数,字符数,中文汉字,英文单词,击键次数,最高奶蛙,主要应用\n"
    let january = "2025-01-31,250,380,220,30,500,"
    let february = "2025-02-01,250,520,200,50,606,"
    let escaped = "\"A, \"\"B\"\"\"\n"
    assertEqual(store.exportCSV(), header + january + "奶豆," + escaped + february + "奶粉,\"Editor\"\n",
                "chronological CSV, quoting and character-mode daily members")
    store.countMode = .words
    assertEqual(store.todayPrimaryCount, 250, "switch back to words")
    assertEqual(store.todayHourlyCounts().reduce(0, +), 250, "hourly word count")
    assertEqual(store.recentDaysAppBreakdown().map(\.count), [460, 40], "aggregate apps across days")
    assertEqual(store.exportCSV(), header + january + "小奶蛙," + escaped + february + "小奶蛙,\"Editor\"\n",
                "word-mode CSV preserves both totals")
    store.countMode = .characters
    store.record(englishChars: 10_000, otherChars: 20_000, keystrokes: 80_000)
    assertEqual(store.lifetimeWords, 500, "character-only input leaves collection progress unchanged")
    assertEqual(store.unlockedFrogTiers, [1], "no extra awards for characters")
    store.resetToday()
    assertEqual(store.lifetimeWords, 250, "reset subtracts only today's words in character mode")
    assertEqual(store.todayStats, DayStats(), "reset clears all daily counters")
    assertEqual(store.currentWPM, 0, "reset clears speed")
    assertEqual(store.unlockedFrogTiers, [1], "reset preserves earned awards")

    let reloaded = fixture.load()
    assertEqual(reloaded.statusBarStyle, .minimal, "persisted status bar style")
    assertEqual(reloaded.pinyinMode, .shuangpin, "persisted pinyin mode")
    assertEqual(reloaded.countMode, .characters, "persisted count mode")
    assertEqual(reloaded.todayPrimaryCount, 0, "persisted reset")
    assertEqual(reloaded.lifetimeWords, 250, "no double-counting on reload")
    assertEqual(reloaded.unlockedFrogTiers, [1], "award survives reload below threshold")
    assertEqual(reloaded.exportCSV(), header + january + "奶豆," + escaped + "2025-02-01,0,0,0,0,0,,\"\"\n",
                "reset leaves January intact and exports a blank member and app")
    for _ in 1...70 {
        fixture.advance()
        reloaded.record(cjkChars: 25)
    }
    reloaded.saveNow()
    let april = fixture.load()
    assertEqual(april.todayPrimaryCount, 25, "automatic date rollover on record")
    assertEqual(april.days.count, 72, "retain every day across several months")
    assertEqual(april.days["2025-01-31"]?.count(for: .words), 250, "retain history beyond a month")
    assertEqual(april.lifetimeWords, 2_000, "retained words contribute after several months")
    assertEqual(april.unlockedFrogTiers, [1, 7], "second award is bean")
}

@MainActor
private func testMigration(in dir: URL) throws {
    let csv = Fixture(dir, "rank.json").load()
    csv.record(cjkChars: 25, appBundleID: "notes", appName: "Notes")
    csv.record(englishWords: 10, englishChars: 80, appBundleID: "editor", appName: "Editor")
    assertTrue(csv.exportCSV().contains("\"Notes\""), "CSV top app by words")
    csv.countMode = .characters
    assertTrue(csv.exportCSV().contains("\"Editor\""), "CSV top app by characters")

    let fixture = Fixture(dir, "legacy.json")
    let legacy = """
    {
      "countMode": "words", "pinyinMode": "quanpin", "statusBarStyle": "ringAndCount",
      "dailyGoal": 3000, "accentTheme": "indigo",
      "days": {
        "2025-01-31": { "cjkChars": 420, "englishWords": 80, "englishChars": 350,
                        "otherChars": 20, "keystrokes": 900 }
      }
    }
    """
    try Data(legacy.utf8).write(to: fixture.url)
    let old = fixture.load()
    assertEqual(old.todayPrimaryCount, 500, "legacy day without hourly or app fields")
    assertEqual(old.statusBarStyle, .frogAndCount, "legacy ringAndCount style")
    assertEqual(old.unlockedFrogTiers, [1], "backfill from legacy totals")

    let complete = Fixture(dir, "six-awards.json")
    let sixAwards = """
    {
      "countMode": "characters",
      "unlockedFrogTiers": [1, 2, 3, 4, 5, 6],
      "days": {
        "2024-11-01": { "cjkChars": 29000, "englishWords": 1000, "englishChars": 4000 },
        "2025-01-31": { "cjkChars": 2000, "englishWords": 8000, "englishChars": 48000 }
      }
    }
    """
    try Data(sixAwards.utf8).write(to: complete.url)
    let migrated = complete.load()
    let eight: Set<Int> = [1, 7, 2, 8, 3, 9, 4, 10]
    assertEqual(migrated.todayPrimaryCount, 50_000, "legacy character-mode day")
    assertEqual(migrated.lifetimeWords, 40_000, "migrate words from all days")
    assertEqual(migrated.unlockedFrogTiers, eight, "old six awards must not grant angel or god")
    migrated.saveNow()
    let saved = try JSONDecoder().decode(PersistedData.self, from: Data(contentsOf: complete.url))
    assertEqual(saved.unlockedFrogTiers, [1, 2, 3, 4, 5, 6], "retain legacy awards separately")
    assertEqual(Set(saved.collectedFamily), eight, "save new collection IDs separately")
    let reloaded = complete.load()
    assertEqual(reloaded.unlockedFrogTiers, eight, "repeat migration is stable")
    reloaded.resetToday()
    let reset = complete.load()
    assertEqual(reset.lifetimeWords, 30_000, "reset the migrated day")
    assertEqual(reset.unlockedFrogTiers, eight, "retain cat even below 38,000")
}

@main
struct TestRunner {
    @MainActor
    static func main() {
        do {
            let fm = FileManager.default
            // Foundation's temporaryDirectory can ignore the runner's TMPDIR on macOS.
            let base = ProcessInfo.processInfo.environment["TMPDIR"] ?? NSTemporaryDirectory()
            let dir = URL(fileURLWithPath: base, isDirectory: true)
                .appendingPathComponent("WordCounter-\(UUID())", isDirectory: true)
            try fm.createDirectory(at: dir, withIntermediateDirectories: false)
            defer { try? fm.removeItem(at: dir) }

            testInput()
            try testGallery()
            testDailyMerges()
            print("PASS Input, 11 original portraits, daily merges and visitors")
            testCollection(in: dir)
            testStatsAndCSV(in: dir)
            try testMigration(in: dir)
            print("PASS All 11 thresholds, daily and monthly stats, modes, reset, CSV and migration")
            print("All WordCounter 奶家人 unit tests passed!")
        } catch {
            fail("Test setup or file I/O: \(error)")
        }
    }
}

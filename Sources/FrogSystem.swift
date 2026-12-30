import Foundation

/// Declaration order follows the collection. Raw values 1...6 are persisted by older builds.
enum FrogTier: Int, CaseIterable, Codable, Identifiable {
    case babyFrog = 1
    case bean = 7
    case powder = 2
    case egg = 8
    case chick = 3
    case mouse = 9
    case milkyFrog = 4
    case cat = 10
    case angel = 5
    case fish = 11
    case god = 6

    var id: Int { rawValue }

    // Keep the filenames from the family gallery so each portrait can be traced to its source.
    private var entry: (name: String, file: String, quip: String) {
        switch self {
        case .babyFrog:  return ("小奶蛙", "fam-01-cacf4573", "我先迈出一小步。")
        case .bean:      return ("奶豆", "fam-06-d3d910e9", "标点里最像我的，是句号。")
        case .powder:    return ("奶粉", "fam-04-a89db901", "叉会儿腰，等你下句。")
        case .egg:       return ("奶蛋", "fam-02-1129e7f1", "好点子正在孵化。")
        case .chick:     return ("奶鸡", "fam-09-944fd7ec", "这段写得真有气势。")
        case .mouse:     return ("奶鼠", "fam-03-76e07cb5", "举手！我有个想法。")
        case .milkyFrog: return ("奶蛙", "fam-00-42d724a9", "哈哈哈哈哈哈哈！")
        case .cat:       return ("奶猫", "fam-11-336879ba", "键盘借我躺一下。")
        case .angel:     return ("奶天使", "fam-15-4da30746", "灵感落在你手上了。")
        case .fish:      return ("奶鱼", "fam-12-7037f469", "准许你摸一会儿鱼。")
        case .god:       return ("奶神", "fam-14-29938d38", "今日，收笔封神。")
        }
    }

    var name: String { entry.name }
    var assetName: String { entry.file }
    var quip: String { entry.quip }

    /// Visitors arrive halfway between two consecutive merges, without consuming frogs.
    static let mergeTiers: [FrogTier] = [.babyFrog, .powder, .chick, .milkyFrog, .angel, .god]
    var isVisitor: Bool { !Self.mergeTiers.contains(self) }

    var dailyThreshold: Int {
        switch self {
        case .bean: return Self.babyFrog.dailyThreshold * 3 / 2
        case .egg: return Self.powder.dailyThreshold * 3 / 2
        case .mouse: return Self.chick.dailyThreshold * 3 / 2
        case .cat: return Self.milkyFrog.dailyThreshold * 3 / 2
        case .fish: return Self.angel.dailyThreshold * 3 / 2
        default: return FrogPondState.unitStep << (rawValue - 1)
        }
    }

    var collectionThreshold: Int {
        switch self {
        case .babyFrog: return 500
        case .bean: return 2_000
        case .powder: return 5_000
        case .egg: return 9_000
        case .chick: return 14_000
        case .mouse: return 20_000
        case .milkyFrog: return 28_000
        case .cat: return 38_000
        case .angel: return 50_000
        case .fish: return 64_000
        case .god: return 80_000
        }
    }

    var collectionLabel: String {
        if collectionThreshold < 10_000 { return collectionThreshold.formatted() }
        let value = Double(collectionThreshold) / 10_000
        return value.formatted(.number.precision(.fractionLength(0...1))) + "万"
    }

    static func collected(totalWords: Int) -> Set<Int> {
        Set(allCases.filter { totalWords >= $0.collectionThreshold }.map(\.rawValue))
    }
}

struct FrogPondState: Equatable {
    static let unitStep = 250

    let wordCount: Int
    /// The newest member leads the lineup, followed by the remaining binary merge results.
    let frogs: [FrogTier]
    let godCount: Int

    var highestTier: FrogTier? { frogs.first }

    var nextTier: FrogTier? {
        FrogTier.allCases.first { $0.dailyThreshold > wordCount }
    }

    var wordsToNext: Int {
        if let nextTier { return nextTier.dailyThreshold - wordCount }
        return FrogTier.god.dailyThreshold - wordCount % FrogTier.god.dailyThreshold
    }

    var progress: Double {
        let start = godCount > 0 ? godCount * FrogTier.god.dailyThreshold : (highestTier?.dailyThreshold ?? 0)
        return Double(wordCount - start) / Double(wordCount - start + wordsToNext)
    }

    func hint(unit: String) -> String {
        let next = nextTier ?? .god
        let action = next == .babyFrog || next.isVisitor ? "遇见" : "合成"
        return "再写 \(wordsToNext.formatted()) \(unit)\(action)\(next.name)"
    }

    static func compute(wordCount: Int) -> Self {
        let count = max(0, wordCount)
        let gods = count / FrogTier.god.dailyThreshold
        let units = count / unitStep
        var members: [FrogTier] = []
        if let newest = FrogTier.allCases.last(where: { count >= $0.dailyThreshold }), newest.isVisitor {
            members.append(newest)
        }
        if gods > 0 { members.append(.god) }
        for tier in FrogTier.mergeTiers.dropLast().reversed() where units & (1 << (tier.rawValue - 1)) != 0 {
            members.append(tier)
        }
        return Self(wordCount: count, frogs: members, godCount: gods)
    }
}

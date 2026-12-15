import SwiftUI
import Foundation

/// Authentic 奶家人 (Milky Family) evolution chain.
/// Every 50 words summons 1 Lv.1 小奶蛙; identical pairs merge automatically (2048 / 合成大奶蛙 style).
enum FrogTier: Int, CaseIterable, Codable, Identifiable, Comparable {
    case babyFrog = 1
    case powder = 2
    case chick = 3
    case milkyFrog = 4
    case angel = 5
    case god = 6

    var id: Int { rawValue }

    static func < (lhs: FrogTier, rhs: FrogTier) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var name: String {
        switch self {
        case .babyFrog: return "小奶蛙"
        case .powder: return "奶粉"
        case .chick: return "奶鸡"
        case .milkyFrog: return "大奶蛙"
        case .angel: return "奶天使"
        case .god: return "奶神"
        }
    }

    var shortName: String {
        switch self {
        case .babyFrog: return "小奶蛙"
        case .powder: return "奶粉"
        case .chick: return "奶鸡"
        case .milkyFrog: return "大奶蛙"
        case .angel: return "奶天使"
        case .god: return "奶神"
        }
    }

    /// Backing 512px 3D PNG filename inside Resources/Frogs/
    var assetName: String {
        switch self {
        case .babyFrog, .milkyFrog, .angel, .god:
            return "milky_frog"
        case .powder:
            return "milky_powder"
        case .chick:
            return "milky_chick"
        }
    }

    /// Units of 50 words needed to synthesize this tier via binary merge (2^(level-1)).
    var unitWeight: Int {
        1 << (rawValue - 1)
    }

    /// Single-day word threshold: 50, 100, 200, 400, 800, 1600.
    var thresholdWords: Int {
        FrogPondState.unitStep * unitWeight
    }

    var thresholdLabel: String {
        let w = thresholdWords
        if w >= 1_000 {
            if w % 1000 == 0 {
                return "\(w / 1000)k"
            }
            return String(format: "%.1fk", Double(w) / 1_000.0)
        }
        return "\(w)"
    }

    var quip: String {
        switch self {
        case .babyFrog: return "呱？刚冒头！"
        case .powder: return "赚点奶粉钱~"
        case .chick: return "咕咕狂敲中"
        case .milkyFrog: return "我是大奶蛙呱！"
        case .angel: return "心流起飞了~"
        case .god: return "奶神降临！"
        }
    }

    var badgeColor: Color {
        switch self {
        case .babyFrog: return Color(red: 0.52, green: 0.82, blue: 0.44)
        case .powder: return Color(red: 0.42, green: 0.72, blue: 0.94)
        case .chick: return Color(red: 0.96, green: 0.56, blue: 0.30)
        case .milkyFrog: return Color(red: 0.94, green: 0.74, blue: 0.18)
        case .angel: return Color(red: 0.62, green: 0.78, blue: 1.0)
        case .god: return Color(red: 0.96, green: 0.66, blue: 0.22)
        }
    }

    /// Visual hierarchy size inside the pond.
    var pondDiameter: CGFloat {
        switch self {
        case .babyFrog: return 42
        case .powder: return 52
        case .chick: return 56
        case .milkyFrog: return 64
        case .angel: return 70
        case .god: return 78
        }
    }
}

struct PondFrogInstance: Identifiable, Equatable {
    let id: String
    let tier: FrogTier
}

struct FrogPondState: Equatable {
    /// Every 50 words spawns 1 Lv.1 小奶蛙; identical pairs merge automatically.
    static let unitStep: Int = 50

    let wordCount: Int
    let totalUnits: Int
    let frogs: [PondFrogInstance]
    let highestTier: FrogTier?
    let progressInUnit: Int
    let wordsToNextSpawn: Int
    let nextMergedTier: FrogTier
    let isChainMerge: Bool
    let kingOverflowCount: Int

    var unitProgressRatio: Double {
        Double(progressInUnit) / Double(Self.unitStep)
    }

    var nextHintText: String {
        if totalUnits == 0 {
            return "再敲 \(wordsToNextSpawn) 字召唤小奶蛙"
        }
        if isChainMerge {
            return "再敲 \(wordsToNextSpawn) 字 → 连锁合成\(nextMergedTier.name)"
        }
        if nextMergedTier == .babyFrog {
            return "再敲 \(wordsToNextSpawn) 字 → 召唤\(nextMergedTier.name)"
        }
        return "再敲 \(wordsToNextSpawn) 字 → 合成\(nextMergedTier.name)"
    }

    static func compute(wordCount: Int) -> FrogPondState {
        let safeCount = max(0, wordCount)
        let units = safeCount / unitStep
        let remainder = safeCount % unitStep
        let toNext = unitStep - remainder

        let topWeight = FrogTier.god.unitWeight // 32 (1600 words)
        let gods = units / topWeight
        let lowerBits = units % topWeight

        var instances: [PondFrogInstance] = []
        if gods > 0 {
            instances.append(PondFrogInstance(id: "god-main", tier: .god))
        }

        for level in stride(from: FrogTier.angel.rawValue, through: 1, by: -1) {
            if let tier = FrogTier(rawValue: level), (lowerBits & tier.unitWeight) != 0 {
                instances.append(PondFrogInstance(id: "tier-\(level)", tier: tier))
            }
        }

        let visibleFrogs = Array(instances.prefix(5))
        let highest = visibleFrogs.first?.tier

        let nextUnits = units + 1
        let lowestSetBit = nextUnits & -nextUnits
        let mergeSteps = lowestSetBit.trailingZeroBitCount
        let clampedLevel = min(FrogTier.god.rawValue, mergeSteps + 1)
        let nextTier = FrogTier(rawValue: clampedLevel) ?? .god
        let isChain = mergeSteps >= 2

        return FrogPondState(
            wordCount: safeCount,
            totalUnits: units,
            frogs: visibleFrogs,
            highestTier: highest,
            progressInUnit: remainder,
            wordsToNextSpawn: toNext,
            nextMergedTier: nextTier,
            isChainMerge: isChain,
            kingOverflowCount: max(0, gods - 1)
        )
    }

    static func unlockedTiers(forPeakWordCount peakWordCount: Int) -> Set<Int> {
        var result = Set<Int>()
        for tier in FrogTier.allCases where peakWordCount >= tier.thresholdWords {
            result.insert(tier.rawValue)
        }
        return result
    }
}

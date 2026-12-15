import Foundation

enum PinyinMode: String, Codable, CaseIterable, Identifiable {
    case quanpin
    case shuangpin

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .quanpin: return "全拼"
        case .shuangpin: return "双拼"
        }
    }
}

struct PinyinEstimator {
    /// Standard Mandarin Pinyin syllables (including common variants such as er, ng, hm, etc.).
    static let validSyllables: Set<String> = [
        "a", "ai", "an", "ang", "ao",
        "ba", "bai", "ban", "bang", "bao", "bei", "ben", "beng", "bi", "bian", "biao", "bie", "bin", "bing", "bo", "bu",
        "ca", "cai", "can", "cang", "cao", "ce", "cei", "cen", "ceng", "cha", "chai", "chan", "chang", "chao", "che", "chen", "cheng", "chi", "chong", "chou", "chu", "chua", "chuai", "chuan", "chuang", "chui", "chun", "chuo", "ci", "cong", "cou", "cu", "cuan", "cui", "cun", "cuo",
        "da", "dai", "dan", "dang", "dao", "de", "dei", "den", "deng", "di", "dia", "dian", "diao", "die", "ding", "diu", "dong", "dou", "du", "duan", "dui", "dun", "duo",
        "e", "ei", "en", "eng", "er",
        "fa", "fan", "fang", "fei", "fen", "feng", "fiao", "fo", "fou", "fu",
        "ga", "gai", "gan", "gang", "gao", "ge", "gei", "gen", "geng", "gong", "gou", "gu", "gua", "guai", "guan", "guang", "gui", "gun", "guo",
        "ha", "hai", "han", "hang", "hao", "he", "hei", "hen", "heng", "hong", "hou", "hu", "hua", "huai", "huan", "huang", "hui", "hun", "huo",
        "ji", "jia", "jian", "jiang", "jiao", "jie", "jin", "jing", "jiong", "jiu", "ju", "juan", "jue", "jun",
        "ka", "kai", "kan", "kang", "kao", "ke", "kei", "ken", "keng", "kong", "kou", "ku", "kua", "kuai", "kuan", "kuang", "kui", "kun", "kuo",
        "la", "lai", "lan", "lang", "lao", "le", "lei", "leng", "li", "lia", "lian", "liang", "liao", "lie", "lin", "ling", "liu", "lo", "long", "lou", "lu", "luan", "lue", "lun", "luo", "lv", "lve",
        "ma", "mai", "man", "mang", "mao", "me", "mei", "men", "meng", "mi", "mian", "miao", "mie", "min", "ming", "miu", "mo", "mou", "mu",
        "na", "nai", "nan", "nang", "nao", "ne", "nei", "nen", "neng", "ni", "nian", "niang", "niao", "nie", "nin", "ning", "niu", "nong", "nou", "nu", "nuan", "nue", "nun", "nuo", "nv", "nve",
        "o", "ou",
        "pa", "pai", "pan", "pang", "pao", "pei", "pen", "peng", "pi", "pian", "piao", "pie", "pin", "ping", "po", "pou", "pu",
        "qi", "qia", "qian", "qiang", "qiao", "qie", "qin", "qing", "qiong", "qiu", "qu", "quan", "que", "qun",
        "ran", "rang", "rao", "re", "ren", "reng", "ri", "rong", "rou", "ru", "rua", "ruan", "rui", "run", "ruo",
        "sa", "sai", "san", "sang", "sao", "se", "sen", "seng", "sha", "shai", "shan", "shang", "shao", "she", "shei", "shen", "sheng", "shi", "shou", "shu", "shua", "shuai", "shuan", "shuang", "shui", "shun", "shuo", "si", "song", "sou", "su", "suan", "sui", "sun", "suo",
        "ta", "tai", "tan", "tang", "tao", "te", "tei", "teng", "ti", "tian", "tiao", "tie", "ting", "tong", "tou", "tu", "tuan", "tui", "tun", "tuo",
        "wa", "wai", "wan", "wang", "wei", "wen", "weng", "wo", "wu",
        "xi", "xia", "xian", "xiang", "xiao", "xie", "xin", "xing", "xiong", "xiu", "xu", "xuan", "xue", "xun",
        "ya", "yan", "yang", "yao", "ye", "yi", "yin", "ying", "yo", "yong", "you", "yu", "yuan", "yue", "yun",
        "za", "zai", "zan", "zang", "zao", "ze", "zei", "zen", "zeng", "zha", "zhai", "zhan", "zhang", "zhao", "zhe", "zhei", "zhen", "zheng", "zhi", "zhong", "zhou", "zhu", "zhua", "zhuai", "zhuan", "zhuang", "zhui", "zhun", "zhuo", "zi", "zong", "zou", "zu", "zuan", "zui", "zun", "zuo"
    ]

    static let validInitials: Set<String> = [
        "b", "p", "m", "f", "d", "t", "n", "l", "g", "k", "h",
        "j", "q", "x", "zh", "ch", "sh", "r", "z", "c", "s", "y", "w"
    ]

    static func estimateHanziCount(_ raw: String, mode: PinyinMode) -> Int {
        let letters = raw.lowercased().filter { $0 >= "a" && $0 <= "z" }
        guard !letters.isEmpty else { return 0 }

        switch mode {
        case .shuangpin:
            return max(1, (letters.count + 1) / 2)
        case .quanpin:
            return estimateQuanpinCount(Array(letters))
        }
    }

    private static func estimateQuanpinCount(_ chars: [Character]) -> Int {
        let n = chars.count
        guard n > 0 else { return 0 }

        var minCost = Array(repeating: Double.infinity, count: n + 1)
        var syllableCount = Array(repeating: Int.max, count: n + 1)
        minCost[0] = 0.0
        syllableCount[0] = 0

        let maxSyllableLen = 6

        for i in 0..<n {
            let baseCost = minCost[i]
            let baseCount = syllableCount[i]
            guard baseCost.isFinite else { continue }

            let upper = min(n, i + maxSyllableLen)
            for j in (i + 1)...upper {
                let slice = String(chars[i..<j])
                let stepCost: Double?
                if validSyllables.contains(slice) {
                    stepCost = 1.0
                } else if validInitials.contains(slice) {
                    stepCost = 1.15
                } else if j == i + 1 {
                    stepCost = 1.3
                } else {
                    stepCost = nil
                }

                guard let cost = stepCost else { continue }
                let candidateCost = baseCost + cost
                let candidateCount = baseCount + 1

                let isBetterCost = candidateCost < minCost[j] - 1e-9
                let isTieWithFewerSyllables = abs(candidateCost - minCost[j]) <= 1e-9 && candidateCount < syllableCount[j]
                if isBetterCost || isTieWithFewerSyllables {
                    minCost[j] = candidateCost
                    syllableCount[j] = candidateCount
                }
            }
        }

        return max(1, syllableCount[n])
    }
}

import Foundation

struct TextContribution: Equatable {
    var cjkChars: Int = 0
    var englishWords: Int = 0
    var englishChars: Int = 0
    var otherChars: Int = 0
    var remainingPreedit: String = ""
    var consumedPrefixLength: Int = 0
}

enum TextDeltaAnalyzer {
    static func isCJKCharacter(_ scalar: UnicodeScalar) -> Bool {
        let v = scalar.value
        switch v {
        case 0x4E00...0x9FFF,     // CJK Unified Ideographs
             0x3400...0x4DBF,     // CJK Unified Ideographs Extension A
             0x20000...0x2A6DF,   // CJK Unified Ideographs Extension B
             0x2A700...0x2B73F,   // Extension C
             0x2B740...0x2B81F,   // Extension D
             0x2B820...0x2CEAF,   // Extension E
             0xF900...0xFAFF,     // CJK Compatibility Ideographs
             0x3040...0x309F,     // Hiragana
             0x30A0...0x30FF,     // Katakana
             0xAC00...0xD7AF:     // Hangul Syllables
            return true
        default:
            return false
        }
    }

    static func isCJKPunctuation(_ scalar: UnicodeScalar) -> Bool {
        let v = scalar.value
        return (0x3000...0x303F).contains(v) || (0xFF00...0xFFEF).contains(v)
    }

    static func isASCIIAlphanumeric(_ scalar: UnicodeScalar) -> Bool {
        let v = scalar.value
        return (0x30...0x39).contains(v) || (0x41...0x5A).contains(v) || (0x61...0x7A).contains(v)
    }

    static func analyzeCommittedDelta(
        _ text: String,
        imeActive: Bool,
        commitKeyWasReturn: Bool
    ) -> TextContribution {
        guard !text.isEmpty else { return TextContribution() }

        var committedSlice = text[...]
        var remainingPreedit = ""

        if imeActive && !commitKeyWasReturn {
            // Split off trailing ASCII lowercase letters / apostrophes (IME preedit remainder, e.g. "我想chi" or "ni'hao").
            var splitIndex = text.endIndex
            while splitIndex > text.startIndex {
                let prevIndex = text.index(before: splitIndex)
                let ch = text[prevIndex]
                if (ch >= "a" && ch <= "z") || ch == "'" {
                    splitIndex = prevIndex
                } else {
                    break
                }
            }

            if splitIndex < text.endIndex {
                let tail = text[splitIndex..<text.endIndex]
                let lettersOnly = tail.filter { $0 >= "a" && $0 <= "z" }
                if !lettersOnly.isEmpty {
                    committedSlice = text[text.startIndex..<splitIndex]
                    remainingPreedit = String(lettersOnly)
                }
            }
        }

        var result = TextContribution()
        result.remainingPreedit = remainingPreedit
        result.consumedPrefixLength = committedSlice.count

        var inASCIIWord = false

        for scalar in committedSlice.unicodeScalars {
            if isCJKCharacter(scalar) {
                if inASCIIWord {
                    inASCIIWord = false
                }
                result.cjkChars += 1
            } else if isASCIIAlphanumeric(scalar) {
                if !inASCIIWord {
                    result.englishWords += 1
                    inASCIIWord = true
                }
                result.englishChars += 1
            } else if CharacterSet.whitespacesAndNewlines.contains(scalar) {
                inASCIIWord = false
            } else if CharacterSet.controlCharacters.contains(scalar) {
                inASCIIWord = false
            } else {
                inASCIIWord = false
                result.otherChars += 1
            }
        }

        return result
    }
}

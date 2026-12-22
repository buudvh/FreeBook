import Foundation

/// Tách từ ghép tiếng Anh ngoài từ điển của frontend ViPocket v2.1.3 (`compound_reading`
/// trong `phonemizer.rs`): tách gạch nối → camelCase → quy hoạch động tách từ dính
/// 6–28 chữ thành ≥2 từ con tiếng Anh có trong từ điển (DeepSeek, fine-tuning, openrouter).
enum ViPocketEnglishCompound {
    static func reading(_ word: String, dictionary: SeaG2P) -> String? {
        if word.contains("-") {
            let parts = word.split(separator: "-").map(String.init)
            if parts.count > 1 {
                let readings = parts.map {
                    resolveAtom($0, dictionary: dictionary)
                        ?? resolveCamel($0, dictionary: dictionary)
                }
                if readings.allSatisfy({ $0 != nil }) {
                    return readings.compactMap { $0 }.joined(separator: " ")
                }
            }
        }
        return resolveCamel(word, dictionary: dictionary)
            ?? splitJoined(word, dictionary: dictionary)
    }

    private static func lookupEnglish(_ part: String, dictionary: SeaG2P) -> String? {
        if let override = ViPocketFrontend.pronunciations[part.lowercased()] {
            return ViPocketFrontend.adaptPhonemes(
                raw: override, sourceWord: part, isEnglish: true
            )
        }
        guard let found = dictionary.lookupViPocket(word: part, preferEnglish: true),
              found.isEnglish else { return nil }
        return ViPocketFrontend.adaptPhonemes(
            raw: found.raw, sourceWord: part, isEnglish: true
        )
    }

    private static func resolveAtom(_ part: String, dictionary: SeaG2P) -> String? {
        if let override = ViPocketFrontend.pronunciations[part.lowercased()] {
            return ViPocketFrontend.adaptPhonemes(
                raw: override, sourceWord: part, isEnglish: true
            )
        }
        if ViPocketFrontend.isExplicitSpelledAcronym(part)
            || ViPocketFrontend.isAllCapsAcronym(part) {
            return ViPocketFrontend.spellLetters(part)
        }
        return lookupEnglish(part, dictionary: dictionary)
            ?? splitJoined(part, dictionary: dictionary)
    }

    private static func resolveCamel(_ part: String, dictionary: SeaG2P) -> String? {
        let chars = Array(part)
        guard chars.count > 1 else { return nil }
        var parts: [String] = []
        var start = 0
        for index in 1..<chars.count {
            let previous = chars[index - 1]
            let current = chars[index]
            let nextIsLower = index + 1 < chars.count && chars[index + 1].isLowercase
            let boundary = (previous.isLowercase && current.isUppercase)
                || (previous.isUppercase && current.isUppercase && nextIsLower)
            if boundary {
                parts.append(String(chars[start..<index]))
                start = index
            }
        }
        parts.append(String(chars[start...]))
        guard parts.count > 1 else { return nil }
        let readings = parts.map { resolveAtom($0, dictionary: dictionary) }
        guard readings.allSatisfy({ $0 != nil }) else { return nil }
        return readings.compactMap { $0 }.joined(separator: " ")
    }

    private static func splitJoined(_ part: String, dictionary: SeaG2P) -> String? {
        let text = part.lowercased()
        guard (6...28).contains(text.count),
              text.unicodeScalars.allSatisfy({ (97...122).contains($0.value) }) else { return nil }
        let chars = Array(text)
        var best: [[String]?] = Array(repeating: nil, count: chars.count + 1)
        best[0] = []
        for end in 3...chars.count {
            for start in 0...(end - 3) {
                guard let before = best[start] else { continue }
                if let current = best[end], current.count <= before.count + 1 { continue }
                let piece = String(chars[start..<end])
                if let reading = lookupEnglish(piece, dictionary: dictionary) {
                    best[end] = before + [reading]
                }
            }
        }
        guard let found = best[chars.count], found.count > 1 else { return nil }
        return found.joined(separator: " ")
    }
}

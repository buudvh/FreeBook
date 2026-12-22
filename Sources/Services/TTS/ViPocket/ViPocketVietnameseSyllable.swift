import Foundation

/// Âm tiết tiếng Việt tự suy + cứu token OOV non-ASCII của frontend ViPocket v2.1.3
/// (`vi_syllable_to_ipa` / `strip_latin_diacritics` / `resolve_non_ascii_oov` trong
/// `phonemizer.rs`): token ngoài từ điển như "catốt", "microlít", "Đ", "Schönberger"
/// không còn bị bỏ — tách tiền/hậu tố, gỡ dấu Latin rồi tra / tách từ ghép / đánh vần.
enum ViPocketVietnameseSyllable {
    /// Thứ tự cứu OOV non-ASCII (sau tra từ điển + tách từ ghép ở vòng lặp chính):
    /// âm tiết Việt nguyên token → tách tiền tố (Việt/Anh) + hậu tố (Việt) →
    /// gỡ dấu Latin rồi tra từ điển → tách từ ghép → đánh vần dạng đã gỡ dấu.
    static func resolveNonASCIIOOV(_ token: String, dictionary: SeaG2P) -> String? {
        if !token.lowercased().contains(where: { "fjwz".contains($0) }) {
            if let vietnamese = ipa(for: token) { return vietnamese }
            let chars = Array(token)
            if chars.count >= 4 {
                for boundary in 2...(chars.count - 2) {
                    let prefix = String(chars[..<boundary])
                    let suffix = String(chars[boundary...])
                    if let prefixPhones = lookupVietnameseOrEnglish(prefix, dictionary: dictionary),
                       let suffixPhones = lookupVietnameseOnly(suffix, dictionary: dictionary) {
                        return prefixPhones + " " + suffixPhones
                    }
                }
            }
        }

        let ascii = stripLatinDiacritics(token)
        if !ascii.isEmpty, ascii != token {
            if let found = dictionary.lookupViPocket(word: ascii, preferEnglish: true) {
                return ViPocketFrontend.adaptPhonemes(
                    raw: found.raw, sourceWord: ascii, isEnglish: found.isEnglish
                )
            }
            if let compound = ViPocketEnglishCompound.reading(ascii, dictionary: dictionary) {
                return compound
            }
            return ViPocketFrontend.spellLetters(ascii)
        }
        return nil
    }

    private static func lookupVietnameseOnly(_ part: String, dictionary: SeaG2P) -> String? {
        if let found = dictionary.lookupViPocket(word: part), !found.isEnglish {
            return ViPocketFrontend.adaptPhonemes(
                raw: found.raw, sourceWord: part, isEnglish: false
            )
        }
        return ipa(for: part)
    }

    private static func lookupVietnameseOrEnglish(_ part: String, dictionary: SeaG2P) -> String? {
        if let override = ViPocketFrontend.pronunciations[part.lowercased()] {
            return ViPocketFrontend.adaptPhonemes(
                raw: override, sourceWord: part, isEnglish: true
            )
        }
        if let vietnamese = lookupVietnameseOnly(part, dictionary: dictionary) {
            return vietnamese
        }
        guard let found = dictionary.lookupViPocket(word: part) else { return nil }
        return ViPocketFrontend.adaptPhonemes(
            raw: found.raw, sourceWord: part, isEnglish: found.isEnglish
        )
    }

    /// Gỡ dấu Latin về ASCII: phân rã NFD rồi bỏ dấu tổ hợp, kèm bảng chữ không phân rã được
    /// (đ→d, ß→ss, ø→o, ł→l, æ→ae, œ→oe, ð→d).
    static func stripLatinDiacritics(_ word: String) -> String {
        var result = ""
        for scalar in word.decomposedStringWithCanonicalMapping.unicodeScalars {
            switch scalar.value {
            case 0x0111, 0x00F0: result += "d" // đ, ð
            case 0x0110, 0x00D0: result += "D" // Đ, Ð
            case 0x00DF: result += "ss" // ß
            case 0x00F8: result += "o" // ø
            case 0x00D8: result += "O" // Ø
            case 0x0142: result += "l" // ł
            case 0x0141: result += "L" // Ł
            case 0x00E6: result += "ae" // æ
            case 0x00C6: result += "AE" // Æ
            case 0x0153: result += "oe" // œ
            case 0x0152: result += "OE" // Œ
            default:
                if scalar.isASCII, scalar.properties.isAlphabetic {
                    result.unicodeScalars.append(scalar)
                }
            }
        }
        return result
    }

    /// Một âm tiết tiếng Việt ⇒ IPA theo luật onset / glide / nucleus / coda / thanh.
    /// Trả `nil` khi không khớp khuôn âm tiết (để tầng trên thử cách cứu khác).
    static func ipa(for syllable: String) -> String? {
        var tone = ""
        var baseNFD = ""
        for scalar in syllable.lowercased()
            .decomposedStringWithCanonicalMapping.unicodeScalars {
            switch scalar.value {
            case 0x0300: tone = "↘"
            case 0x0301: tone = "↗"
            case 0x0309: tone = "↓"
            case 0x0303: tone = "ʔ↗"
            case 0x0323: tone = "ʔ↓"
            default: baseNFD.unicodeScalars.append(scalar)
            }
        }
        let base = baseNFD.precomposedStringWithCanonicalMapping
        guard !base.isEmpty else { return nil }
        if base == "đ" { return "dˈəː" + tone }

        var onset: String?
        var afterOnset = ""
        let onsetPatterns: [(String, String)] = [
            ("ngh", "ŋ"), ("ng", "ŋ"), ("nh", "ɲ"), ("ch", "ʧ"), ("tr", "ʈʂ"),
            ("th", "θ"), ("ph", "f"), ("kh", "x"), ("gh", "ɣ"), ("qu", "kw")
        ]
        for (pattern, ipa) in onsetPatterns where base.hasPrefix(pattern) {
            onset = ipa
            afterOnset = String(base.dropFirst(pattern.count))
            break
        }
        if onset == nil, base.hasPrefix("gi") {
            let rest = String(base.dropFirst(2))
            onset = "ʝ"
            afterOnset = rest.isEmpty ? "i" : rest
        }
        if onset == nil {
            guard let first = base.first else { return nil }
            let rest = String(base.dropFirst())
            switch first {
            case "b": onset = "b"; afterOnset = rest
            case "c", "k": onset = "k"; afterOnset = rest
            case "d": onset = "z"; afterOnset = rest
            case "đ": onset = "d"; afterOnset = rest
            case "g": onset = "ɣ"; afterOnset = rest
            case "h": onset = "h"; afterOnset = rest
            case "l": onset = "l"; afterOnset = rest
            case "m": onset = "m"; afterOnset = rest
            case "n": onset = "n"; afterOnset = rest
            case "p": onset = "p"; afterOnset = rest
            case "r": onset = "ɹ"; afterOnset = rest
            case "s": onset = "ʂ"; afterOnset = rest
            case "t": onset = "t"; afterOnset = rest
            case "v": onset = "v"; afterOnset = rest
            case "x": onset = "s"; afterOnset = rest
            default: onset = ""; afterOnset = base
            }
        }
        guard let onsetValue = onset, !afterOnset.isEmpty else { return nil }

        var glide = ""
        var afterGlide = afterOnset
        if onsetValue != "kw" {
            if afterGlide.hasPrefix("u"),
               let second = afterGlide.dropFirst().first,
               "eêyơ".contains(second) {
                glide = "w"
                afterGlide = String(afterGlide.dropFirst())
            } else if afterGlide.hasPrefix("o"),
                      let second = afterGlide.dropFirst().first,
                      "aăe".contains(second) {
                glide = "w"
                afterGlide = String(afterGlide.dropFirst())
            }
        }

        var nucleus: String?
        var afterNucleus = ""
        let nucleusPatterns: [(String, String)] = [
            ("iê", "iɛ"), ("yê", "iɛ"), ("ia", "iə"), ("ya", "iə"),
            ("uô", "uə"), ("ua", "uə"), ("ươ", "yə"), ("ưa", "yə"),
            ("a", "aː"), ("ă", "a"), ("â", "ə"), ("e", "ɛ"), ("ê", "e"),
            ("i", "i"), ("y", "i"), ("o", "ɔ"), ("ô", "o"), ("ơ", "əː"),
            ("u", "u"), ("ư", "y")
        ]
        for (pattern, ipa) in nucleusPatterns where afterGlide.hasPrefix(pattern) {
            nucleus = ipa
            afterNucleus = String(afterGlide.dropFirst(pattern.count))
            break
        }
        guard let nucleusValue = nucleus else { return nil }

        let coda: String
        switch afterNucleus {
        case "": coda = ""
        case "m": coda = "m"
        case "n": coda = "n"
        case "ng": coda = "ŋ"
        case "nh": coda = "ɲ"
        case "p": coda = "p"
        case "t": coda = "t"
        case "c": coda = "k"
        case "ch": coda = "c"
        case "i", "y": coda = "j"
        case "o", "u": coda = "w"
        default: return nil
        }
        return onsetValue + glide + "ˈ" + nucleusValue + tone + coda
    }
}

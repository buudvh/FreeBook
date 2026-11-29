import Foundation

/// Đợt 12 của tên Nhật (1.3.1168, anh Bửu gửi file xuất truyện Hokage: "Nhiều âm nhật ko đúng lắm") — bản chép
/// `JP_HONORIFICS` / `jp_compose_detail` / `Meanings.jp_learn` của `Docs/Plans/local-name-filter-lac/name_meaning.py`:
///
/// 1. **Kính ngữ Nhật** ở cuối tên người (君 酱 桑 样 様 殿 前辈 老师) ⇒ "Romaji-kun": 津一君 ⇒ Tsuichi-kun, 兜君 ⇒ Kabuto-kun.
///    Phần trước kính ngữ được phép 1 chữ (chỉ tra cả từ trong bảng / bảng học được).
/// 2. **Học tên rời trong lượt lọc** (`learn`): tên đầy đủ có nghĩa từ điển "Họ Tên" romaji mà họ khớp bảng (药师兜 =
///    Yakushi Kabuto ⇒ 兜 = Kabuto); tên ghép được thành họ + tên (夏目津一 ⇒ 津一 = Tsuichi, đoán; 竹内璃奈子 ⇒ 璃奈子 =
///    Rinako, đoán) ⇒ tên đứng riêng ra cùng cách đọc. Bảng gốc vẫn thắng; mục học được xét ngay sau "cả từ trong bảng".
extension LocalNameFilterJapaneseNames {
    /// Một tên học được trong lượt lọc.
    struct Learned: Sendable, Equatable {
        let romaji: String
        let isGuessed: Bool
    }

    /// Một nửa (họ / tên) của tên ghép được.
    struct Part: Sendable {
        let word: Word
        let romaji: String
        let isGuessed: Bool
    }

    /// Kết quả ghép kèm hai nửa (`nil` khi ghép cả từ).
    struct Composed: Sendable {
        let text: String
        let isGuessed: Bool
        let parts: [Part]?
    }

    /// Kính ngữ ⇒ romaji, dài trước (`JP_HONORIFIC_ORDER`).
    static let honorifics: [(word: Word, romaji: String)] = [
        ("前辈", "senpai"), ("老师", "sensei"), ("君", "kun"), ("桑", "san"), ("样", "sama"), ("様", "sama"), ("殿", "dono"),
        ("酱", "chan"),
    ].map { (Word($0.0), $0.1) }

    /// Kính ngữ ở cuối `word` (tên phải dài hơn kính ngữ) ⇒ phần trước + romaji.
    func honorific(of word: Word) -> (core: Word, romaji: String)? {
        for item in Self.honorifics where word.count > item.word.count && word.suffix(item.word.count) == item.word {
            return (word.dropLast(item.word.count), item.romaji)
        }
        return nil
    }

    /// `jp_learn`: `cores` = phần tên của các tên người trong lượt (đã bóc danh xưng + kính ngữ) kèm nghĩa từ điển của cả
    /// phần đó (`LocalNameFilterProperNames.nameLike`, `nil` = không có). Lượt 1 học từ nghĩa từ điển, lượt 2 từ phép ghép
    /// họ + tên; mục đầu thắng.
    func learn(_ cores: [(core: Word, dictionaryMeaning: String?)]) -> [Word: Learned] {
        var learned: [Word: Learned] = [:]
        for item in cores {
            guard let meaning = item.dictionaryMeaning else { continue }
            let words = meaning.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
            guard words.count == 2, words.allSatisfy(Self.isRomajiWord) else { continue }
            let core = item.core
            guard core.count >= 2 else { continue }
            for split in 1...min(maxPartLength, core.count - 1) {
                guard let surname = surnames[core.slice(0, split)],
                      Self.normalized(surname.romaji) == Self.normalized(words[0]),
                      core.count - split <= maxPartLength else { continue }
                let rest = core.slice(split, core.count)
                if learned[rest] == nil { learned[rest] = Learned(romaji: words[1], isGuessed: false) }
                break
            }
        }
        for item in cores where item.dictionaryMeaning == nil {
            guard let parts = composeDetail(item.core)?.parts else { continue }
            for part in parts where given[part.word] == nil && surnames[part.word] == nil && learned[part.word] == nil {
                learned[part.word] = Learned(romaji: part.romaji, isGuessed: part.isGuessed)
            }
        }
        return learned
    }

    /// `JP_ROMAJI_WORD`: chữ hoa đầu (A–Z, Ā Ī Ū Ē Ō) rồi ≥ 1 chữ thường (a–z, ā ī ū ē ō).
    static func isRomajiWord(_ text: String) -> Bool {
        let scalars = Array(text.unicodeScalars)
        guard scalars.count >= 2, let first = scalars.first else { return false }
        let upperMacrons: Set<UInt32> = [0x100, 0x12A, 0x16A, 0x112, 0x14C]
        let lowerMacrons: Set<UInt32> = [0x101, 0x12B, 0x16B, 0x113, 0x14D]
        guard (0x41...0x5A).contains(first.value) || upperMacrons.contains(first.value) else { return false }
        return scalars.dropFirst().allSatisfy { (0x61...0x7A).contains($0.value) || lowerMacrons.contains($0.value) }
    }

    /// `jp_norm`: thường, bỏ dấu dài, gộp nguyên âm dài (ou ⇒ o, oo ⇒ o, uu ⇒ u).
    static func normalized(_ romaji: String) -> String {
        var plain = ""
        for scalar in romaji.lowercased().unicodeScalars {
            switch scalar.value {
            case 0x101: plain += "a"
            case 0x12B: plain += "i"
            case 0x16B: plain += "u"
            case 0x113: plain += "e"
            case 0x14D: plain += "o"
            default: plain.unicodeScalars.append(scalar)
            }
        }
        return plain
            .replacingOccurrences(of: "ou", with: "o")
            .replacingOccurrences(of: "oo", with: "o")
            .replacingOccurrences(of: "uu", with: "u")
    }
}

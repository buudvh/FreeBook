import Foundation

/// Romaji cho **nút [Nhật]** của panel Dịch / màn Sửa từ (`LocalNameFilterPhonetic.japanese`) — 1.3.1306, anh Bửu 2026-12-14:
/// "Đoán nghĩa nhật còn nhiều từ đoán ko đúng ko đc" (tự sửa tự duyệt). Bản chép `Guess` của
/// `Tools/lac-export/jp_phonetic_button.py` (đổi luật thì sửa Python, chạy `--eval` trên file Name, rồi mới sửa đây). Chỉ
/// đường nút: phép ghép của bộ lọc (`LocalNameFilterJapaneseNames.compose`, bản chép `jp_compose`) giữ nguyên và được gọi lại.
///
/// Một mảnh tên (đã bóc kính ngữ):
/// 1. `compose` (nhận 1 chữ) trên từng dạng chữ của `LocalNameFilterJapaneseCharForms` — nguyên chữ ⇒ gấp phồn thể / chữ
///    Nhật ⇒ bí danh chữ Trung ⇒ dạng Nhật bảng giữ (德 ⇒ 徳, 黑 ⇒ 黒…).
/// 2. Không ghép được ⇒ thử mọi chỗ tách họ | tên (mỗi nửa ≤ `maxPartLength`): nửa có trong bảng (họ / tên) thì lấy, không
///    thì đoán theo chữ Hán, rồi theo chữ phiên âm (`LocalNameFilterJapaneseKanaChars`). Nhận chỗ tách khi có nửa ≥ 2 chữ
///    trong bảng, hoặc tên ≥ 4 chữ đọc trọn bằng chữ Hán; tên 3 chữ chỉ tách khi họ 2 chữ có trong bảng; cả từ đọc trọn bằng
///    chữ phiên âm thì chỉ tách khi cả hai nửa có trong bảng. Điểm (cao thắng, bằng thì chỗ tách sớm hơn): số nửa ≥ 2 chữ
///    trong bảng, họ 2 chữ > 3 chữ > 1 chữ, số nửa trong bảng. Trước đây tên không ghép được ra một từ dính
///    (佐天泪子 ⇒ "Satenruiko", nay "Saten Ruiko").
/// 3. Không chỗ tách nào qua ⇒ đoán cả từ theo chữ Hán, rồi theo chữ phiên âm (卡卡西 ⇒ Kakashi); cả hai hỏng mà có chỗ tách
///    hai nửa đọc được ⇒ lấy chỗ tách điểm cao nhất.
///
/// Đo trên Names.txt của anh (mục Hepburn): tên đầy đủ chưa có trong bảng đúng 65,8 % ⇒ 67,9 %, không phiên được 170 ⇒ 111;
/// một từ chưa có trong bảng 0,8 % ⇒ 16,2 %, không phiên được 332 ⇒ 73; mục đã có trong bảng giữ 97,7 %; không mục nào đang
/// đúng thành sai.
struct LocalNameFilterJapaneseGuess {
    typealias Word = LocalNameFilterWord
    /// (số nửa ≥ 2 chữ có trong bảng, ưu tiên độ dài họ, số nửa có trong bảng) — so như bộ ba của Python.
    typealias Score = (Int, Int, Int)

    let table: LocalNameFilterJapaneseNames

    private enum Source {
        case known, kanji, kana
    }

    private struct Part {
        let romaji: String
        let source: Source
    }

    /// Họ 2 chữ > 3 chữ > 1 chữ (`{2: 3, 3: 2, 1: 1}` của Python).
    private static let headPreference: [Int: Int] = [2: 3, 3: 2, 1: 1]

    /// Romaji của một mảnh tên; `nil` = không đọc được.
    func reading(of word: Word) -> String? {
        for form in LocalNameFilterJapaneseCharForms.forms(of: word) {
            if let composed = table.compose(form, allowsSingle: true) { return composed.text }
        }
        let length = word.count
        let kanji = kanjiGuess(word)
        let wholeKana = kanji == nil ? LocalNameFilterJapaneseKanaChars.reading(of: word) : nil
        guard length >= 3 else { return kanji ?? wholeKana }
        var best: (score: Score, text: String)?
        var relaxed: (score: Score, text: String)?
        for split in 1..<length {
            let headWord = word.slice(0, split)
            let tailWord = word.slice(split, length)
            guard headWord.count <= table.maxPartLength, tailWord.count <= table.maxPartLength,
                  let head = part(headWord, in: table.surnames),
                  let tail = part(tailWord, in: table.given) else { continue }
            let strong = (head.source == .known && headWord.count >= 2 ? 1 : 0)
                + (tail.source == .known && tailWord.count >= 2 ? 1 : 0)
            let weak = (head.source == .known ? 1 : 0) + (tail.source == .known ? 1 : 0)
            let score: Score = (strong, Self.headPreference[split] ?? 0, weak)
            let text = head.romaji + " " + tail.romaji
            if relaxed.map({ score > $0.score }) ?? true { relaxed = (score, text) }
            let allKanji = head.source != .kana && tail.source != .kana
            if strong == 0 && !(length >= 4 && allKanji) { continue }
            if wholeKana != nil && strong < 2 { continue }
            if length == 3 && !(head.source == .known && headWord.count == 2) { continue }
            if best.map({ score > $0.score }) ?? true { best = (score, text) }
        }
        if let best { return best.text }
        if let relaxed, kanji == nil, wholeKana == nil { return relaxed.text }
        return kanji ?? wholeKana
    }

    /// Một nửa: có trong `entries` (theo các dạng chữ) ⇒ đoán theo chữ Hán ⇒ theo chữ phiên âm.
    private func part(_ word: Word, in entries: [Word: LocalNameFilterJapaneseNames.Entry]) -> Part? {
        for form in LocalNameFilterJapaneseCharForms.forms(of: word) {
            if let entry = entries[form] { return Part(romaji: entry.romaji, source: .known) }
        }
        if let guess = kanjiGuess(word) { return Part(romaji: guess, source: .kanji) }
        if let guess = LocalNameFilterJapaneseKanaChars.reading(of: word) { return Part(romaji: guess, source: .kana) }
        return nil
    }

    /// `LocalNameFilterJapaneseNames.guess` với cách đọc từng chữ tra theo các dạng chữ: chữ đầu lấy cách đọc đầu tên, chữ
    /// sau lấy cách đọc giữa / cuối (thiếu thì lấy cách kia).
    private func kanjiGuess(_ word: Word) -> String? {
        var joined = ""
        for (index, scalar) in word.scalars.enumerated() {
            guard let readings = readings(of: scalar) else { return nil }
            let (first, second) = index == 0 ? (readings.start, readings.after) : (readings.after, readings.start)
            let piece = first.isEmpty ? second : first
            guard !piece.isEmpty else { return nil }
            joined += piece
        }
        return LocalNameFilterJapaneseNames.collapse(joined)
    }

    private func readings(of scalar: UInt32) -> LocalNameFilterJapaneseNames.Readings? {
        for form in LocalNameFilterJapaneseCharForms.forms(of: Word(scalars: [scalar])) {
            if let readings = table.chars[form[0]] { return readings }
        }
        return nil
    }
}

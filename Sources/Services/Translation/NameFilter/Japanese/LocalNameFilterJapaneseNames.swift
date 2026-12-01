import Foundation

/// Bảng **tên Nhật** của Lọc name local — công tắc "Ưu tiên tên Nhật" theo truyện (2026-11-29, anh Bửu duyệt plan A + B
/// ngày 28/11): tên người chưa có trong từ điển, viết bằng chữ Hán, ghép thành romaji (山中莉野 "Sơn Trung Lị Dã" ⇒
/// "Yamanaka Rino"). Đóng trong app ở `Sources/Resources/Translation/NameFilterJapaneseNames.json` (định dạng 1, sinh bằng
/// `Tools/lac-export/export_jp_names.py` rồi lớp A2 `extend_jp_names.py`; bản tham chiếu Python dùng cùng file ở
/// `Docs/Plans/local-name-filter-lac/jp-names-src/jp_names.json`):
///
/// - `surnames` / `given`: họ / tên (khoá 1–`maxPartLength` chữ giản thể) ⇒ romaji + nguồn: 0 = học từ VietPhrase / gói Name
///   anime của người dùng (tin), 1 = mecab-ipadic (ghép được nhưng gắn cờ **đoán** — cách đọc từ điển ngoài, có thể không
///   phải cách truyện dùng).
/// - `chars`: chữ ⇒ (cách đọc khi đứng đầu tên, cách đọc ở giữa / cuối) — chỉ dùng để **đoán** nửa còn thiếu.
///
/// Phép ghép (`compose`) là bản chép đúng `jp_compose` của `Docs/Plans/local-name-filter-lac/name_meaning.py` (= `compose`
/// trong `SPEC` của `export_jp_names.py`), chạy trên **code point** như `str` của Python.
///
/// Đọc **một lần** mỗi tiến trình (`static let` khởi tạo lười, an toàn luồng) và chỉ khi có truyện bật công tắc — lượt lọc
/// / bộ ghép nghĩa lấy `shared` ngoài main. Thiếu / hỏng file ⇒ `nil` + log ❌ ⇒ như tắt công tắc (không sập).
final class LocalNameFilterJapaneseNames: Sendable {
    typealias Word = LocalNameFilterWord

    struct Entry: Sendable {
        let romaji: String
        /// Lấy từ mecab-ipadic (nguồn 1), không phải học từ VietPhrase ⇒ cờ "đoán".
        let isFromDictionary: Bool
    }

    struct Readings: Sendable {
        /// Cách đọc khi chữ đứng đầu phần đoán; rỗng = không có.
        let start: String
        /// Cách đọc khi chữ đứng sau; rỗng = không có.
        let after: String
    }

    static let resourceName = "NameFilterJapaneseNames"
    /// `format` của bảng mà bản này hiểu.
    static let supportedFormat = 1
    /// Độ dài phần tên (đã bóc danh xưng) được ghép — `jp_compose` của Python.
    static let nameLengths = 2...6
    /// Nguồn mecab-ipadic trong bảng (`JP_SOURCE_DICT`).
    private static let dictionarySource = 1

    /// `nil` = thiếu / hỏng file (đã log ❌).
    static let shared: LocalNameFilterJapaneseNames? = load()

    let maxPartLength: Int
    let surnames: [Word: Entry]
    let given: [Word: Entry]
    let chars: [UInt32: Readings]

    init(maxPartLength: Int, surnames: [Word: Entry], given: [Word: Entry], chars: [UInt32: Readings]) {
        self.maxPartLength = maxPartLength
        self.surnames = surnames
        self.given = given
        self.chars = chars
    }

    // MARK: - Ghép

    /// Romaji của phần tên `word` (đã bóc danh xưng) + cờ đoán; `nil` = không ghép được (đi tiếp đường Hán-Việt). Thứ tự:
    /// 1. cả từ (≤ `maxPartLength` chữ) là một tên hoặc một họ;
    /// 2. họ + tên đều có trong bảng — ưu tiên họ 2 chữ, rồi ít nửa lấy từ mecab-ipadic, rồi họ dài hơn;
    /// 3. họ (≥ 2 chữ) có trong bảng + tên đoán theo từng chữ (họ dài trước) ⇒ đoán;
    /// 4. tên (≥ 2 chữ) có trong bảng + họ (≥ 2 chữ) đoán theo từng chữ (tên dài trước) ⇒ đoán.
    ///
    /// Đợt 12 (`+Learning`): `learned` = tên học được trong lượt lọc, xét ngay sau bước 1; `allowsSingle` = nhận phần tên
    /// 1 chữ (phần trước kính ngữ: 兜君) — 1 chữ chỉ tra cả từ.
    func compose(
        _ word: Word,
        learned: [Word: Learned]? = nil,
        allowsSingle: Bool = false
    ) -> (text: String, isGuessed: Bool)? {
        composeDetail(word, learned: learned, allowsSingle: allowsSingle).map { ($0.text, $0.isGuessed) }
    }

    /// Như `compose`, kèm hai nửa (họ, tên) khi ghép theo họ + tên — `jp_compose_detail`.
    func composeDetail(_ word: Word, learned: [Word: Learned]? = nil, allowsSingle: Bool = false) -> Composed? {
        let length = word.count
        guard (allowsSingle ? 1 : Self.nameLengths.lowerBound) <= length, length <= Self.nameLengths.upperBound else {
            return nil
        }
        if length <= maxPartLength, let whole = given[word] ?? surnames[word] {
            return Composed(text: whole.romaji, isGuessed: whole.isFromDictionary, parts: nil)
        }
        if let known = learned?[word] {
            return Composed(text: known.romaji, isGuessed: known.isGuessed, parts: nil)
        }
        var best: (score: (Int, Int, Int), composed: Composed)?
        for split in 1..<max(length, 1) where split <= maxPartLength && length - split <= maxPartLength {
            let headWord = word.slice(0, split)
            let tailWord = word.slice(split, length)
            guard let head = surnames[headWord], let tail = given[tailWord] else { continue }
            let dictionaryCount = (head.isFromDictionary ? 1 : 0) + (tail.isFromDictionary ? 1 : 0)
            let score = (split == 2 ? 1 : 0, -dictionaryCount, split)
            if let current = best, !(score > current.score) { continue }
            best = (score, Composed(
                text: head.romaji + " " + tail.romaji,
                isGuessed: dictionaryCount > 0,
                parts: [
                    Part(word: headWord, romaji: head.romaji, isGuessed: head.isFromDictionary),
                    Part(word: tailWord, romaji: tail.romaji, isGuessed: tail.isFromDictionary),
                ]
            ))
        }
        if let best { return best.composed }
        for split in stride(from: min(maxPartLength, length - 1), through: 2, by: -1) {
            let headWord = word.slice(0, split)
            let tailWord = word.slice(split, length)
            guard let head = surnames[headWord], length - split <= maxPartLength, let tail = guess(tailWord) else { continue }
            return Composed(text: head.romaji + " " + tail, isGuessed: true, parts: [
                Part(word: headWord, romaji: head.romaji, isGuessed: head.isFromDictionary),
                Part(word: tailWord, romaji: tail, isGuessed: true),
            ])
        }
        for tailLength in stride(from: min(maxPartLength, length - 2), through: 2, by: -1) {
            let headLength = length - tailLength
            let tailWord = word.suffix(tailLength)
            guard let tail = given[tailWord], headLength >= 2, headLength <= maxPartLength else { continue }
            let headWord = word.slice(0, headLength)
            guard let head = guess(headWord) else { continue }
            return Composed(text: head + " " + tail.romaji, isGuessed: true, parts: [
                Part(word: headWord, romaji: head, isGuessed: true),
                Part(word: tailWord, romaji: tail.romaji, isGuessed: tail.isFromDictionary),
            ])
        }
        return nil
    }

    /// Đoán theo từng chữ (`jp_guess`): chữ đầu lấy cách đọc đầu tên, chữ sau lấy cách đọc giữa / cuối (thiếu thì lấy cách
    /// kia); chữ nào không có cách đọc ⇒ `nil`. Không `private`: nút "Nhật" của màn Sửa từ (`LocalNameFilterPhonetic`) đoán
    /// cả cụm không ghép được.
    func guess(_ word: Word) -> String? {
        var joined = ""
        for (index, scalar) in word.scalars.enumerated() {
            guard let readings = chars[scalar] else { return nil }
            let (first, second) = index == 0 ? (readings.start, readings.after) : (readings.after, readings.start)
            let piece = first.isEmpty ? second : first
            guard !piece.isEmpty else { return nil }
            joined += piece
        }
        return Self.collapse(joined)
    }

    /// Gộp nguyên âm dài (ou ⇒ o, oo ⇒ o, uu ⇒ u — đúng thứ tự `str.replace` của Python) rồi viết hoa chữ đầu, còn lại thường
    /// (`str.capitalize()`).
    static func collapse(_ romaji: String) -> String {
        let folded = romaji
            .replacingOccurrences(of: "ou", with: "o")
            .replacingOccurrences(of: "oo", with: "o")
            .replacingOccurrences(of: "uu", with: "u")
        guard let first = folded.first else { return folded }
        return String(first).uppercased() + folded.dropFirst().lowercased()
    }

    // MARK: - Nạp

    private static func load() -> LocalNameFilterJapaneseNames? {
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "json"),
              let data = try? Data(contentsOf: url) else {
            AppLogger.shared.log("❌ [LọcName] Không đọc được \(resourceName).json trong bundle — tắt ghép tên Nhật")
            return nil
        }
        guard let table = parse(data) else {
            AppLogger.shared.log("❌ [LọcName] \(resourceName).json sai định dạng (cần format \(supportedFormat)) — tắt ghép tên Nhật")
            return nil
        }
        return table
    }

    /// Đọc bảng định dạng 1; sai định dạng ⇒ `nil`. Mục lỗi lẻ (thiếu romaji, nguồn không phải số) bị bỏ qua.
    static func parse(_ data: Data) -> LocalNameFilterJapaneseNames? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              (root["format"] as? Int) == supportedFormat,
              let maxPartLength = root["maxPartLength"] as? Int, maxPartLength > 0,
              let surnameTable = root["surnames"] as? [String: Any],
              let givenTable = root["given"] as? [String: Any],
              let charTable = root["chars"] as? [String: Any] else { return nil }
        func entries(_ table: [String: Any]) -> [Word: Entry] {
            var result: [Word: Entry] = [:]
            result.reserveCapacity(table.count)
            for (key, value) in table {
                guard let pair = value as? [Any], pair.count >= 2, let romaji = pair[0] as? String, !romaji.isEmpty,
                      let source = pair[1] as? Int else { continue }
                result[Word(key)] = Entry(romaji: romaji, isFromDictionary: source == dictionarySource)
            }
            return result
        }
        var chars: [UInt32: Readings] = [:]
        chars.reserveCapacity(charTable.count)
        for (key, value) in charTable {
            let scalars = Array(key.unicodeScalars)
            guard scalars.count == 1, let pair = value as? [Any], pair.count >= 2 else { continue }
            let readings = Readings(start: pair[0] as? String ?? "", after: pair[1] as? String ?? "")
            guard !readings.start.isEmpty || !readings.after.isEmpty else { continue }
            chars[scalars[0].value] = readings
        }
        return LocalNameFilterJapaneseNames(
            maxPartLength: maxPartLength, surnames: entries(surnameTable), given: entries(givenTable), chars: chars
        )
    }
}

import Foundation

/// Nghĩa **phần tên riêng** của nghĩa đề xuất theo từ điển (plan `Docs/Plans/2026-11-27-nghia-ten-tay-huyen.md` mục 2–3)
/// — `Meanings` của bản tham chiếu `Docs/Plans/local-name-filter-lac/name_meaning.py`:
///
/// - `nameLike`: nghĩa thô trong từ điển (Name 3 lớp rồi VP 3 lớp, `LocalNameFilterDictionaries.dictionaryValue`) ⇒ chọn
///   bằng `pick` ⇒ chỉ nhận khi viết hoa chữ đầu (nghĩa kiểu tên).
/// - `pick`: nghĩa đầu (tách `/` `|` `¦`, bỏ mục rỗng); "Ưu tiên tên Latin" (có mô hình) + từ trông như phiên âm ⇒ nghĩa
///   chữ Latin đầu tiên nếu có (班森 Ban Sâm/Benson ⇒ Benson; 金边 Kim Biên/Phnom Penh giữ Kim Biên).
/// - `properAll`: tách theo dấu ngăn `separators` (`·` `.` `・` `-` `－`…; bỏ dấu ngăn, nối bằng dấu cách); mỗi mảnh: cả
///   mảnh `coverEntry` ⇒ nghĩa đó; phủ **trọn** bằng mục ≥ 2 chữ `coverEntry` (từ trái, thử dài → ngắn) ⇒ ghép
///   (贝克兰德 + 东区); còn sót chữ lẻ ⇒ không ghép
///   lai ("Mạc Bear"): Latin + mảnh trông như phiên âm ⇒ mô hình đoán (`isGuessed`); còn lại ⇒ âm Hán-Việt như cũ (họ theo
///   Danh sách họ ở mảnh đầu của tên người).
/// - `coverEntry` (siết 2026-11-27, anh Bửu duyệt — bỏ ca lạ 黑礁岛 ⇒ "Black Lagoon đảo", 炎珠草 ⇒ "Viên viêm châu thảo"):
///   **mọi** mục từ điển dùng làm một phần của nghĩa (cả mảnh — phần riêng trước đuôi / danh xưng, mảnh tách theo `·` — và
///   mục ghép) phải `nameLike` **và** nghĩa là kiểu tên Hán-Việt (không phải chữ Latin, viết hoa chữ đầu **mọi** từ: "Đông
///   Khu") hoặc chữ Latin mà khoá có **≥ 1 chữ** thuộc tập chữ phiên âm (`hasTranslitChar` — không dùng ngưỡng "≥ nửa"
///   vì tập thiếu nhiều chữ thông dụng như 戴 里 图 铎). Chỉ đường "cả từ" (`nameLike` của cả name, ở
///   `LocalNameFilterMeaningBuilder`) không siết.
/// - Tập chữ phiên âm (`LocalNameFilterTranslitChars`, đóng trong app — cách C) dùng ở **mọi** chế độ: tắt Latin vẫn nhận
///   罗塞尔 ⇒ Russel, 戴里克.伯格 ⇒ Derrick Berg; công tắc chỉ thêm chọn nghĩa Latin (`pick`) + đoán.
/// - `coverAll`: phép phủ trọn cả từ dùng trước khi bóc đuôi (xem hàm).
/// - **Tiền tố** (plan 2026-11-27-phan-loai-name L7 / L10, `prefixed`): mảnh không có cả mảnh trong từ điển mà mở đầu bằng
///   một tiền tố của danh sách "Tiền tố" **đúng loại** của name (2026-12-07, mỗi Phân loại một danh sách — trước là cùng
///   nhóm người / không phải người), dài nhất trước, phần sau ≥ 2 chữ: nghĩa cả mảnh dạng "nghĩa tiền tố + Tên" (老尼尔=lão Neil) ⇒ nhận; không thì
///   phần sau ra tên **Latin** (cả phần / phủ trọn bằng `coverEntry`, hoặc mô hình đoán khi bật Latin và **mọi** chữ là chữ
///   phiên âm) ⇒ "nghĩa tiền tố + tên" theo vị trí (老科勒 ⇒ "lão Kolle"); không ra Latin ⇒ tên người (tiền tố Nhân
///   danh, phần sau ≥ 1 chữ — 1.3.1181) vẫn ghép với tên Hán (小鱼 ⇒ "tiểu Ngư", 老张 ⇒ "lão Trương"), name không phải
///   người đi tiếp như cũ.
/// - **Tên kiểu Latin có tiền tố / hậu tố** (`latinAffixed`, 2026-11-28; lõi `latinCore(of:)` tin Name / VP riêng + công
///   tắc "Nới đoán tên Latin") và lõi Latin của luật phân loại L16 (`hasLatinCore`) — file
///   `LocalNameFilterProperNames+Latin.swift`.
///
/// Một đối tượng cho cả lượt lọc (`LocalNameFilterEngine` giữ) — nhớ kết quả qua mọi lần chụp. **Không khoá**: chỉ dùng
/// trên task của lượt lọc, như `LocalNameFilterDictionaries`.
final class LocalNameFilterProperNames {
    typealias Word = LocalNameFilterWord

    struct Proper {
        let text: String
        /// Có mảnh do mô hình đoán.
        let isGuessed: Bool
    }

    private struct ProperKey: Hashable {
        let piece: Word
        let surnameLength: Int
        let kind: LocalNameFilter.SuffixKind?
    }

    /// Mục từ điển dài nhất thử khi phủ một mảnh (`MAX_PIECE` của Python).
    private static let maxPieceLength = 12
    /// Dấu ngăn tên (`SEPARATORS` của `name_meaning.py`, hai bên phải trùng): `·` (U+00B7), `.`, `•` (U+2022); từ
    /// 2026-12-16 (anh Bửu: "tên và họ có dấu ngăn cách ở giữa" đoán không đúng) thêm các dấu VP của anh dùng giữa tên và họ:
    /// chấm giữa `・` `･` `‧` `∙` `⋅` `˙` `·` (U+0387), chấm toàn khổ `．`, gạch `-` `－` `‐` `‑` `–` `—`. Trước đó dấu lạ đi
    /// thẳng vào mô hình đoán tên Latin ⇒ không đoán được. Đo trên VP (khoá có dấu ngăn, nghĩa hai từ Latin): `-` / `－`
    /// từ 0 % lên ~90 % ra đúng hai từ. Độ dài name (L15, `nameLength`) vẫn chỉ bỏ `·`.
    static let separators: Set<UInt32> = [
        0x00B7, 0x2E, 0x2022,
        0x30FB, 0xFF65, 0x2027, 0x2219, 0x22C5, 0x02D9, 0x0387, 0xFF0E,
        0x2D, 0xFF0D, 0x2010, 0x2011, 0x2013, 0x2014
    ]
    private static let alternativeSeparators: Set<Character> = ["/", "|", "¦"]
    /// Chữ riêng tiếng Việt (ă â đ ê ô ơ ư + chữ có dấu thanh) — đúng bộ `VIET` của Python / `export_translit.py`.
    private static let vietnameseScalars: Set<UInt32> = {
        var set = Set("ăâđêôơưĂÂĐÊÔƠƯàáãèéìíòóõùúýÀÁÃÈÉÌÍÒÓÕÙÚÝĩũĨŨ".unicodeScalars.map(\.value))
        for value in UInt32(0x1EA0)..<UInt32(0x1EFA) { set.insert(value) }
        return set
    }()

    let dictionaries: LocalNameFilterDictionaries
    /// `nil` = tắt "Ưu tiên tên Latin" hoặc bật mà không có mô hình (tải lỗi) — khi đó như tắt. Không `private`: file `+Latin`
    /// (`latinCore(of:)`) dùng.
    let latinModel: LocalNameFilterLatinModel?
    /// Tập chữ phiên âm (code point) — luôn có, không theo công tắc.
    let translitChars: Set<UInt32>
    /// Danh sách "Tiền tố" (`Configuration.prefixes`) theo **loại** rồi theo khoá — ghép nghĩa chỉ dùng bảng đúng loại của
    /// name (`prefixed`, `latinAffixed`; 2026-12-07, anh Bửu chọn "Chỉ đúng loại").
    let prefixes: [LocalNameFilter.SuffixKind: [Word: LocalNameFilter.Suffix]]
    /// Mọi loại gộp (mục đầu thắng) — chỉ cho luật phân loại L16 (`hasLatinCore`, file `+Latin`), chạy trước khi biết loại.
    let anyKindPrefixes: [Word: LocalNameFilter.Suffix]
    let prefixMaxLength: Int
    /// Danh sách "Hậu tố" (`Configuration.suffixes`, kể cả Nhân danh, 1–6 chữ, mục đầu thắng) theo loại rồi theo khoá — chỉ
    /// để tách hậu tố khỏi tên kiểu Latin (`latinAffixed`, `affixes` của `name_meaning.py`), bảng đúng loại của name.
    let affixes: [LocalNameFilter.SuffixKind: [Word: LocalNameFilter.Suffix]]
    let affixMaxLength: Int
    /// Công tắc **"Nới đoán tên Latin"** (hướng b, 2026-11-28, `loose` của `name_meaning.py`): bước mô hình đoán **lõi** của
    /// tên kiểu Latin (`latinCore(of:)`) nhận lõi có ≥ một nửa số chữ là chữ phiên âm (`looksTransliterated`) thay vì mọi
    /// chữ. Chỉ có tác dụng khi có mô hình (bật "Ưu tiên tên Latin").
    let loosensLatinCore: Bool
    /// Bảng tên Nhật khi bật **"Ưu tiên tên Nhật"** (2026-11-29, `Configuration.prefersJapaneseNames`); `nil` = tắt hoặc
    /// thiếu bảng. `LocalNameFilterMeaningBuilder` thử ghép romaji cho tên người trước bước Hán-Việt.
    let japaneseNames: LocalNameFilterJapaneseNames?
    /// Đợt 12: tên Nhật học được trong lượt lọc (`LocalNameFilterJapaneseNames.learn`) — `LocalNameFilterOutputBuilder`
    /// đặt sau khi có đủ tên người của lượt; bộ ghép nghĩa gói tạm đặt theo các tên của gói (`primeJapanese`).
    var japaneseLearned: [Word: LocalNameFilterJapaneseNames.Learned] = [:]
    /// Chuỗi rỗng = không có nghĩa kiểu tên.
    private var nameLikeMemo: [Word: String] = [:]
    /// Như `nameLikeMemo` cho `coverEntry`.
    private var coverEntryMemo: [Word: String] = [:]
    private var properMemo: [ProperKey: Proper] = [:]

    /// `translitChars` mặc định là tập đóng trong app; truyền vào chỉ để thử. `prefixes` rỗng ⇒ không ghép tiền tố.
    /// `affixes` = danh sách "Hậu tố" hiệu lực của lượt (`Configuration.suffixes` — Chung + Riêng truyện), không có mặc
    /// định để chỗ gọi nào cũng phải chọn; `loosensLatinCore` và `japaneseNames` cũng vậy (`Configuration.loosensLatinGuess`
    /// / `prefersJapaneseNames`).
    init(
        dictionaries: LocalNameFilterDictionaries,
        latinModel: LocalNameFilterLatinModel?,
        prefixes: [LocalNameFilter.Suffix] = [],
        affixes: [LocalNameFilter.Suffix],
        loosensLatinCore: Bool,
        japaneseNames: LocalNameFilterJapaneseNames?,
        translitChars: Set<UInt32> = LocalNameFilterTranslitChars.set
    ) {
        self.dictionaries = dictionaries
        self.latinModel = latinModel
        self.loosensLatinCore = loosensLatinCore
        self.japaneseNames = japaneseNames
        self.translitChars = translitChars
        let anyKindPrefixes = LocalNameFilterProperNames.table(prefixes)
        self.anyKindPrefixes = anyKindPrefixes
        self.prefixes = Dictionary(grouping: prefixes, by: \.kind).mapValues(LocalNameFilterProperNames.table)
        prefixMaxLength = anyKindPrefixes.keys.map(\.count).max() ?? 0
        let affixTables = Dictionary(grouping: affixes, by: \.kind).mapValues(LocalNameFilterProperNames.table)
        self.affixes = affixTables
        affixMaxLength = affixTables.values.flatMap(\.keys).map(\.count).max() ?? 0
    }

    /// Bảng tra theo khoá code point: khoá 1–6 chữ, mục đầu thắng (danh sách hiệu lực đặt bản Riêng truyện trước).
    private static func table(_ items: [LocalNameFilter.Suffix]) -> [Word: LocalNameFilter.Suffix] {
        var table: [Word: LocalNameFilter.Suffix] = [:]
        for item in items {
            let word = Word(item.key)
            guard (1...LocalNameFilterSuffixListParser.maxKeyLength).contains(word.count), table[word] == nil else { continue }
            table[word] = item
        }
        return table
    }

    var prefersLatin: Bool { latinModel != nil }

    // MARK: - Từ điển

    /// ≥ một nửa số chữ thuộc tập chữ phiên âm (mọi chế độ).
    func looksTransliterated(_ word: Word) -> Bool {
        guard !translitChars.isEmpty, !word.isEmpty else { return false }
        let hits = word.scalars.reduce(0) { $0 + (translitChars.contains($1) ? 1 : 0) }
        return 2 * hits >= word.count
    }

    /// Có ≥ 1 chữ thuộc tập chữ phiên âm — ngưỡng của luật "mảnh chữ Latin" ở `coverEntry` (session chính chọn,
    /// 2026-11-27): tập 268 chữ thiếu nhiều chữ phiên âm thông dụng (戴 里 图 铎…) nên ngưỡng "≥ nửa" làm hỏng 戴里克 ⇒
    /// Derrick, 所罗门 ⇒ Solomon, 查拉图 ⇒ Zaratul; "≥ 1 chữ" giữ được chúng mà vẫn chặn 黑礁 ⇒ "Black Lagoon" (không chữ
    /// nào). Mất 图铎 ⇒ Tudor khi là mảnh của name dài hơn (cả từ 图铎 vẫn ra Tudor).
    func hasTranslitChar(_ word: Word) -> Bool {
        word.scalars.contains { translitChars.contains($0) }
    }

    /// Nghĩa dùng cho tên trong nghĩa thô `raw` của khoá `key`.
    func pick(_ raw: String, key: Word) -> String {
        let alternatives = raw.split(whereSeparator: { Self.alternativeSeparators.contains($0) })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard let first = alternatives.first else { return "" }
        if latinModel != nil, looksTransliterated(key), let latin = alternatives.first(where: Self.isLatinName) {
            return latin
        }
        return first
    }

    /// Nghĩa kiểu tên của cả khoá (viết hoa chữ đầu), `nil` = không có.
    func nameLike(_ word: Word) -> String? {
        if let cached = nameLikeMemo[word] { return cached.isEmpty ? nil : cached }
        var result = ""
        if let raw = dictionaries.dictionaryValue(word.string) {
            let picked = pick(raw, key: word)
            if picked.first?.isUppercase == true { result = picked }
        }
        nameLikeMemo[word] = result
        return result.isEmpty ? nil : result
    }

    /// `cover_entry`: nghĩa của một mục dùng làm **phần** của nghĩa (cả mảnh, mục ghép) — `nameLike` và (a) không phải chữ
    /// Latin, mọi từ viết hoa chữ đầu; hoặc (b) chữ Latin mà khoá có ≥ 1 chữ phiên âm. Không đạt ⇒ `nil` ("Black Lagoon"
    /// của 黑礁, "Viên viêm châu" của 炎珠).
    func coverEntry(_ word: Word) -> String? {
        if let cached = coverEntryMemo[word] { return cached.isEmpty ? nil : cached }
        var result = ""
        if let meaning = nameLike(word) {
            if Self.isLatinName(meaning) {
                if hasTranslitChar(word) { result = meaning }
            } else if meaning.split(whereSeparator: \.isWhitespace).allSatisfy({ $0.first?.isUppercase == true }) {
                result = meaning
            }
        }
        coverEntryMemo[word] = result
        return result.isEmpty ? nil : result
    }

    /// `is_latin_name`: viết hoa chữ đầu, không có chữ riêng tiếng Việt, có ít nhất một chữ cái.
    static func isLatinName(_ text: String) -> Bool {
        guard text.first?.isUppercase == true, text.contains(where: \.isLetter) else { return false }
        return !text.unicodeScalars.contains { vietnameseScalars.contains($0.value) }
    }

    // MARK: - Tên riêng

    /// Phần tên riêng (có thể có dấu ngăn). `surnameLength` chỉ áp cho mảnh đầu (bước Hán-Việt); `kind` = loại của name
    /// (chọn danh sách tiền tố đúng loại; `nil` = không ghép tiền tố).
    func properAll(_ word: Word, surnameLength: Int, kind: LocalNameFilter.SuffixKind?) -> Proper {
        var texts: [String] = []
        var isGuessed = false
        let pieces = word.scalars.split(omittingEmptySubsequences: false) { Self.separators.contains($0) }
        for (index, piece) in pieces.enumerated() where !piece.isEmpty {
            let proper = self.proper(
                Word(scalars: Array(piece)), surnameLength: index == 0 ? surnameLength : 0, kind: kind
            )
            texts.append(proper.text)
            isGuessed = isGuessed || proper.isGuessed
        }
        return Proper(text: texts.joined(separator: " "), isGuessed: isGuessed)
    }

    /// Một mảnh không có dấu ngăn.
    func proper(_ piece: Word, surnameLength: Int, kind: LocalNameFilter.SuffixKind?) -> Proper {
        let key = ProperKey(piece: piece, surnameLength: surnameLength, kind: kind)
        if let cached = properMemo[key] { return cached }
        let result = uncachedProper(piece, surnameLength: surnameLength, kind: kind)
        properMemo[key] = result
        return result
    }

    private func uncachedProper(_ piece: Word, surnameLength: Int, kind: LocalNameFilter.SuffixKind?) -> Proper {
        if let whole = coverEntry(piece) { return Proper(text: whole, isGuessed: false) }
        if let kind, let prefixed = prefixed(piece, kind: kind) { return prefixed }
        if let covered = cover(piece) { return Proper(text: covered, isGuessed: false) }
        if let latinModel, looksTransliterated(piece), let guess = latinModel.predict(piece.scalars) {
            return Proper(text: guess, isGuessed: true)
        }
        return Proper(text: reading(piece, surnameLength: surnameLength), isGuessed: false)
    }

    // MARK: - Tiền tố

    /// `prefixed` của `name_meaning.py` (xem doc của type); `nil` = không ghép tiền tố.
    ///
    /// **Tên người kiểu Hán** (1.3.1181, anh Bửu: "Tiền tố chưa được áp dụng cho nhân danh của lọc name" — chip ● ở hàng
    /// Tiền tố báo đang dùng mà nghĩa vẫn "Lão Trương"): tên người có tiền tố Nhân danh ở đầu mà phần sau **không** ra tên
    /// Latin ⇒ vẫn ghép "nghĩa tiền tố + phần sau" theo vị trí, phần sau được 1 chữ (老张 ⇒ "lão Trương", 小鱼 ⇒ "tiểu
    /// Ngư"); phần sau = mục từ điển kiểu tên (`coverEntryOrCover`) hoặc âm Hán-Việt (họ theo Danh sách họ). Tiền tố dài nhất
    /// thắng; đường Latin (phần sau ≥ 2 chữ, thử mọi độ dài tiền tố) xét trước và giữ nguyên như cũ. Name không phải người
    /// không đổi. Bản Python tham chiếu (`name_meaning.py`) không có trên máy Windows lúc sửa — chưa chép sang Python.
    private func prefixed(_ piece: Word, kind: LocalNameFilter.SuffixKind) -> Proper? {
        guard let table = prefixes[kind], !table.isEmpty else { return nil }
        let isPerson = kind == .person
        let longest = min(prefixMaxLength, piece.count - (isPerson ? 1 : 2))
        guard longest >= 1 else { return nil }
        var raw: String?
        /// Tiền tố Nhân danh dài nhất khớp đầu tên người — dùng khi không đường nào ra tên Latin.
        var hanPrefix: (prefix: LocalNameFilter.Suffix, length: Int)?
        for length in stride(from: longest, through: 1, by: -1) {
            guard let prefix = table[piece.slice(0, length)] else { continue }
            if raw == nil { raw = dictionaries.dictionaryValue(piece.string).map { pick($0, key: piece) } ?? "" }
            let whole = raw ?? ""
            // Nghĩa cả mảnh dạng "nghĩa tiền tố + Tên" (老尼尔=lão Neil) / "Tên + nghĩa tiền tố".
            switch prefix.position {
            case .before:
                if whole.hasPrefix(prefix.meaning + " "), whole.dropFirst(prefix.meaning.count + 1).first?.isUppercase == true {
                    return Proper(text: whole, isGuessed: false)
                }
            case .after:
                if whole.hasSuffix(" " + prefix.meaning), whole.first?.isUppercase == true {
                    return Proper(text: whole, isGuessed: false)
                }
            }
            if piece.count - length >= 2, let latin = latinName(of: piece.slice(length, piece.count)) {
                return Proper(text: Self.joined(prefix, latin.text), isGuessed: latin.isGuessed)
            }
            if isPerson, hanPrefix == nil { hanPrefix = (prefix, length) }
        }
        guard let hanPrefix else { return nil }
        let rest = piece.slice(hanPrefix.length, piece.count)
        let name = coverEntryOrCover(rest) ?? reading(rest, surnameLength: dictionaries.surnameLength(of: rest))
        return Proper(text: Self.joined(hanPrefix.prefix, name), isGuessed: false)
    }

    /// "nghĩa tiền tố + tên" / "tên + nghĩa tiền tố" theo vị trí của tiền tố.
    private static func joined(_ prefix: LocalNameFilter.Suffix, _ name: String) -> String {
        prefix.position == .before ? "\(prefix.meaning) \(name)" : "\(name) \(prefix.meaning)"
    }

    /// `latin_of`: tên Latin của phần sau tiền tố — cả phần / phủ trọn bằng `coverEntry` mà nghĩa là chữ Latin; không có
    /// trong từ điển ⇒ mô hình đoán khi bật Latin và **mọi** chữ là chữ phiên âm. Không ra Latin ⇒ `nil`.
    func latinName(of rest: Word) -> Proper? {
        if let found = coverEntryOrCover(rest) {
            return Self.isLatinName(found) ? Proper(text: found, isGuessed: false) : nil
        }
        if let latinModel, !translitChars.isEmpty, rest.scalars.allSatisfy({ translitChars.contains($0) }),
           let guess = latinModel.predict(rest.scalars) {
            return Proper(text: guess, isGuessed: true)
        }
        return nil
    }

    // MARK: - Phủ cả từ

    /// `cover_all`: name không phải người có đuôi `suffixLength` chữ — mọi mảnh (tách theo dấu ngăn) có cả mảnh trong từ
    /// điển hoặc phủ trọn được, **và** mục cuối dài hơn đuôi (ranh giới đuôi rơi giữa mục) ⇒ ghép; không ⇒ `nil`. Gọi
    /// **trước** khi bóc đuôi: 贝克兰德 + 东区 ⇒ "Backlund Đông khu" (区 là đuôi ghép nghĩa, bóc trước thì mất 东区); mục cuối
    /// trùng đúng đuôi (三元 + 圣体) ⇒ `nil`, để nghĩa đuôi theo danh sách người dùng ("Tam Nguyên thánh thể").
    ///
    /// Chỉ name có **phần tên Latin thật** (2026-11-28, anh Bửu duyệt cách 2: "tên không phải la tinh thì dùng tiền tố
    /// hậu tố thôi"): ít nhất một mục là chữ Latin **và** khác âm Hán-Việt của khoá (`isRealLatin` — "Tinh La" của 星罗
    /// không tính). Tên kiểu Hán ⇒ `nil` ⇒ luôn bóc tiền tố / hậu tố theo danh sách, VP không nuốt hậu tố (昆仑神宫 ⇒ "Côn
    /// Luân Thần cung", không phải "Côn Luân Thần Cung").
    func coverAll(_ word: Word, suffixLength: Int) -> String? {
        var texts: [String] = []
        var lastLength = 0
        var hasLatin = false
        for piece in word.scalars.split(whereSeparator: { Self.separators.contains($0) }) {
            let piece = Word(scalars: Array(piece))
            if let whole = coverEntry(piece) {
                texts.append(whole)
                lastLength = piece.count
                hasLatin = hasLatin || isRealLatin(whole, key: piece)
                continue
            }
            guard let parts = coverParts(piece), let last = parts.last else { return nil }
            var start = 0
            for part in parts {
                texts.append(part.text)
                hasLatin = hasLatin || isRealLatin(part.text, key: piece.slice(start, start + part.length))
                start += part.length
            }
            lastLength = last.length
        }
        guard !texts.isEmpty, lastLength > suffixLength, hasLatin else { return nil }
        return texts.joined(separator: " ")
    }

    /// Nghĩa `text` của khoá `key` là tên Latin thật: chữ Latin (`isLatinName`) và khác âm Hán-Việt của khoá (không tính
    /// họ) — như `name_meaning.py`.
    private func isRealLatin(_ text: String, key: Word) -> Bool {
        Self.isLatinName(text) && text.lowercased() != reading(key, surnameLength: 0).lowercased()
    }

    /// `cover_entry(w) or cover(w)`: cả cụm là một mục `coverEntry`, không thì phủ trọn bằng các mục ≥ 2 chữ.
    func coverEntryOrCover(_ word: Word) -> String? {
        coverEntry(word) ?? cover(word)
    }

    /// Phủ trọn mảnh bằng các mục ≥ 2 chữ `coverEntry`, khớp dài nhất từ trái; còn chữ lẻ ⇒ `nil`.
    private func cover(_ piece: Word) -> String? {
        coverParts(piece).map { parts in parts.map { $0.text }.joined(separator: " ") }
    }

    /// Các mục phủ trọn mảnh (độ dài + nghĩa), theo thứ tự; còn chữ lẻ ⇒ `nil`.
    private func coverParts(_ piece: Word) -> [(length: Int, text: String)]? {
        var parts: [(length: Int, text: String)] = []
        var start = 0
        let count = piece.count
        while start < count {
            var hit: (end: Int, text: String)?
            for end in stride(from: min(count, start + Self.maxPieceLength), through: start + 2, by: -1) {
                if let text = coverEntry(piece.slice(start, end)) {
                    hit = (end, text)
                    break
                }
            }
            guard let hit else { return nil }
            parts.append((hit.end - start, hit.text))
            start = hit.end
        }
        return parts.isEmpty ? nil : parts
    }

    /// `d.reading(w, sl)`: họ lấy âm trong Danh sách họ (không có thì phiên âm từng chữ), phần còn lại phiên âm từng chữ;
    /// viết hoa chữ đầu mỗi âm. Chữ ngoài bảng phiên âm giữ nguyên.
    func reading(_ word: Word, surnameLength: Int) -> String {
        var parts: [String] = []
        var rest = word.scalars[...]
        if surnameLength > 0 {
            let surname = word.slice(0, surnameLength)
            if let key = surname.termKey, let reading = dictionaries.surnames[key], !reading.isEmpty {
                parts.append(reading)
            } else {
                parts.append(surname.scalars.map { dictionaries.phienAm(scalar: $0) }.joined(separator: " "))
            }
            rest = word.scalars.dropFirst(surnameLength)
        }
        parts.append(contentsOf: rest.map { dictionaries.phienAm(scalar: $0) })
        return LocalNameFilterRules.capitalizeWords(parts.joined(separator: " "))
    }
}

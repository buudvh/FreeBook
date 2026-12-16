import Foundation

/// **Phiên âm Nhật / Anh** cho hai nút "Nhật" | "Anh" ở màn Sửa từ (1.3.1181, anh Bửu: "Thêm 2 dịch sang phiên âm nhật/anh
/// trong sửa từ"; mockup duyệt 2026-12-01 — hai nút cuối hàng aa…AA, bấm ⇒ điền ô nghĩa bằng phiên âm của phần chữ đang
/// chọn). Dùng lại hai bộ của Lọc name local:
/// - **Nhật**: bảng tên Nhật (`LocalNameFilterJapaneseNames`) — kính ngữ ở cuối ⇒ "Romaji-kun" (như đường tên Nhật của bộ
///   lọc), phần còn lại đọc bằng `LocalNameFilterJapaneseGuess` (1.3.1306: ghép theo bảng trên cả dạng chữ phồn thể / chữ
///   Nhật, không ghép được thì tách họ | tên rồi đoán từng nửa, chữ phiên âm kana 卡 玛 娜…; trước đó `compose` rồi `guess`
///   nguyên chữ ⇒ tên không ghép được ra một từ dính, chữ 德 黑 愛 hay 卡 thì "không phiên được"). Bảng nạp qua
///   `LocalNameFilterJapaneseNamesGate` (từ 1.3.1256 tải từ kho dữ liệu app lần đầu cần, ~1 MB).
/// - **Anh**: từ 2026-12-16 tra từ điển của truyện trước (cả cụm, rồi từng mảnh có dấu ngăn), cụm dính thì tách theo vai
///   tên / họ học từ từ điển chung (`LocalNameFilterLatinNameRoles`), còn lại mô hình đoán tên Latin
///   (`LocalNameFilterLatinModelGate`, ~155 KB, chưa có thì tự tải như khi bật "Ưu tiên tên Latin") — 班森 ⇒ Benson; thứ
///   tự ở doc `english`. Trước đó chỉ có mô hình.
/// Cụm có dấu ngăn tên (`LocalNameFilterProperNames.separators`: `·` `.` `・` `-` `－`…) hay dấu cách ⇒ phiên từng mảnh
/// rồi nối bằng dấu cách. Mảnh nào không phiên được ⇒ `nil`
/// (nơi gọi báo, ô nghĩa giữ nguyên).
///
/// **Chỉ phiên phần lõi** (1.3.1187, anh Bửu: "Nếu bật tiền tố hậu tố thì chỉ đoán anh nhật phần lõi sau khi tách tiền hậu
/// tố"): nơi gọi truyền `Affixes` (màn Sửa từ của màn duyệt Lọc name local, chỉ danh sách đang bật công tắc của name, chỉ mục
/// cùng nhóm với name) ⇒ bóc hậu tố dài nhất ở cuối rồi tiền tố dài nhất ở đầu (lõi còn ≥ 1 chữ), phiên lõi, gắn lại nghĩa
/// mục theo vị trí trước / sau như bộ ghép nghĩa: 班森长老 + Anh ⇒ "Benson trưởng lão", 老田中 + Nhật ⇒ "lão Tanaka". Không có
/// mục nào khớp ⇒ phiên cả phần chọn như cũ. Từ 1.3.1245 nút QT và EN / VI tiện ích của màn đó cũng bóc bằng `split` rồi
/// `Split.assemble` bản dịch của lõi (`MeaningTranslateButtonRow`).
enum LocalNameFilterPhonetic {
    typealias Word = LocalNameFilterWord

    /// Tiền tố / hậu tố được bóc trước khi phiên âm (danh sách hiệu lực của truyện, đã lọc theo công tắc + nhóm của name).
    struct Affixes: Sendable {
        let prefixes: [LocalNameFilter.Suffix]
        let suffixes: [LocalNameFilter.Suffix]
    }

    /// Phần chọn đã tách: mục tiền tố / hậu tố bóc được (nếu có) và phần lõi còn lại.
    struct Split: Sendable {
        let prefix: LocalNameFilter.Suffix?
        let core: String
        let suffix: LocalNameFilter.Suffix?

        var isAffixed: Bool { prefix != nil || suffix != nil }

        /// Gắn nghĩa mục quanh phiên âm của lõi theo vị trí: mục "trước tên" đứng trước (tiền tố rồi hậu tố), "sau tên" đứng
        /// sau (tiền tố sát lõi rồi hậu tố).
        func assemble(_ core: String) -> String {
            var front: [String] = []
            var back: [String] = []
            if let prefix {
                if prefix.position == .before { front.append(Self.reading(prefix)) } else { back.append(Self.reading(prefix)) }
            }
            if let suffix {
                if suffix.position == .before { front.append(Self.reading(suffix)) } else { back.append(Self.reading(suffix)) }
            }
            return (front + [core] + back).joined(separator: " ")
        }

        private static func reading(_ item: LocalNameFilter.Suffix) -> String {
            LocalNameFilterRules.firstReading(item.meaning) ?? item.meaning
        }
    }

    /// Tách `text` theo `affixes`: hậu tố dài nhất ở cuối trước, rồi tiền tố dài nhất ở đầu, lõi luôn còn ≥ 1 chữ. `nil`
    /// `affixes` ⇒ không tách.
    static func split(_ text: String, affixes: Affixes?) -> Split {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let affixes else { return Split(prefix: nil, core: trimmed, suffix: nil) }
        let chars = Array(trimmed)
        var suffix: LocalNameFilter.Suffix?
        var suffixLength = 0
        for length in stride(from: chars.count - 1, through: 1, by: -1) {
            let key = String(chars[(chars.count - length)...])
            if let match = affixes.suffixes.first(where: { $0.key == key && !$0.meaning.isEmpty }) {
                suffix = match
                suffixLength = length
                break
            }
        }
        var prefix: LocalNameFilter.Suffix?
        var prefixLength = 0
        for length in stride(from: chars.count - suffixLength - 1, through: 1, by: -1) {
            let key = String(chars[..<length])
            if let match = affixes.prefixes.first(where: { $0.key == key && !$0.meaning.isEmpty }) {
                prefix = match
                prefixLength = length
                break
            }
        }
        let core = String(chars[prefixLength..<(chars.count - suffixLength)])
        return Split(prefix: prefix, core: core, suffix: suffix)
    }

    /// Romaji của `text` (bóc `affixes` nếu có); `nil` = có mảnh không phiên được. Ném lỗi nạp / tải bảng tên Nhật
    /// (`LocalNameFilterJapaneseNamesGate`, từ 1.3.1256 tải từ kho dữ liệu app lần đầu cần).
    static func japanese(_ text: String, affixes: Affixes? = nil) async throws -> String? {
        let parts = split(text, affixes: affixes)
        let pieces = pieces(of: parts.core)
        guard !pieces.isEmpty else { return nil }
        let table = try await LocalNameFilterJapaneseNamesGate.shared.table()
        var romaji: [String] = []
        for piece in pieces {
            guard let reading = japanese(piece, table: table) else { return nil }
            romaji.append(reading)
        }
        return parts.assemble(romaji.joined(separator: " "))
    }

    private static func japanese(_ word: Word, table: LocalNameFilterJapaneseNames) -> String? {
        if let honorific = table.honorific(of: word), let core = japaneseCore(honorific.core, table: table) {
            return core + "-" + honorific.romaji
        }
        return japaneseCore(word, table: table)
    }

    private static func japaneseCore(_ word: Word, table: LocalNameFilterJapaneseNames) -> String? {
        LocalNameFilterJapaneseGuess(table: table).reading(of: word)
    }

    /// Tên Latin cho `text` (bóc `affixes` nếu có); `nil` = có mảnh không ra được. Ném lỗi nạp / tải mô hình (chỉ khi cần
    /// đoán). Thứ tự (2026-12-16, bản tham chiếu `button_ref.py`):
    /// 1. **Cả cụm** có trong từ điển của truyện `bookId` (`dictionaryLatin`) ⇒ lấy nghĩa đó: 约翰·史密斯 = "John Smith".
    /// 2. Có dấu ngăn ⇒ **từng mảnh**: từ điển, không có thì mô hình — 哈莉.奎茵 ⇒ "Harley Quinn" (chỉ mô hình: "Hali Quine";
    ///    đo trên VP: ra y hệt từ 1,5 % lên 27,5 %).
    /// 3. Một mảnh ⇒ tách **vai tên / họ** (`LocalNameFilterLatinNameRoles`): 汤姆克鲁斯 ⇒ "Tom Cruise"; không tách được ⇒
    ///    mô hình đoán cả mảnh như trước.
    static func english(_ text: String, affixes: Affixes? = nil, bookId: String? = nil) async throws -> String? {
        let parts = split(text, affixes: affixes)
        let pieces = pieces(of: parts.core)
        guard !pieces.isEmpty else { return nil }
        let core = parts.core
        let pieceTexts = pieces.map(\.string)
        // Chụp từ điển truyện có thể đọc đĩa lần đầu ⇒ ngoài main.
        let known = await Task.detached(priority: .userInitiated) { () -> (whole: String?, pieces: [String?]) in
            guard let dictionaries = LocalNameFilterDictionaries.capture(bookId: bookId ?? "") else {
                return (nil, [String?](repeating: nil, count: pieceTexts.count))
            }
            if let whole = Self.dictionaryLatin(core, in: dictionaries) { return (whole, []) }
            guard pieceTexts.count > 1 else { return (nil, [nil]) }
            return (nil, pieceTexts.map { Self.dictionaryLatin($0, in: dictionaries) })
        }.value
        if let whole = known.whole {
            logEnglish(core, whole, via: "từ điển")
            return parts.assemble(whole)
        }
        if pieces.count == 1 {
            if let split = await LocalNameFilterLatinNameRoles.prepared().split(pieceTexts[0]) {
                logEnglish(core, split, via: "vai tên / họ")
                return parts.assemble(split)
            }
            let model = try await LocalNameFilterLatinModelGate.shared.model()
            return model.predict(pieces[0].scalars).map(parts.assemble)
        }
        var model: LocalNameFilterLatinModel?
        var names: [String] = []
        for (index, piece) in pieces.enumerated() {
            if let name = known.pieces[index] {
                names.append(name)
                continue
            }
            if model == nil { model = try await LocalNameFilterLatinModelGate.shared.model() }
            guard let guess = model?.predict(piece.scalars) else { return nil }
            names.append(guess)
        }
        return parts.assemble(names.joined(separator: " "))
    }

    /// Nghĩa Latin của cả `text` (≥ 2 chữ) trong từ điển — Name riêng › Chung › gốc, rồi VP riêng › Chung › gốc
    /// (`dictionaryValue`): vế đầu tiên (tách `/` `|` `¦`) là chữ Latin (`isLatinName`: viết hoa chữ đầu, không có chữ riêng
    /// tiếng Việt) **và** khác âm Hán-Việt của các chữ (so chữ thường). VP lẫn tiếng Việt bị chặn ở đây: 约翰 = "Ước Hàn/John"
    /// ⇒ "John"; nghĩa chỉ có tiếng Việt ⇒ `nil`. Âm Hán-Việt bỏ dấu không chặn — đo trên VP chỉ 96 mục trùng kiểu đó, gần
    /// hết là tên thật (薇薇安 Vivian, 尼娜 Nina).
    private static func dictionaryLatin(_ text: String, in dictionaries: LocalNameFilterDictionaries) -> String? {
        guard text.unicodeScalars.count >= 2, let raw = dictionaries.dictionaryValue(text) else { return nil }
        let reading = text.unicodeScalars.map { dictionaries.phienAm(scalar: $0.value) }.joined(separator: " ").lowercased()
        return raw.split(whereSeparator: { $0 == "/" || $0 == "|" || $0 == "¦" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty && LocalNameFilterProperNames.isLatinName($0) && $0.lowercased() != reading }
    }

    private static func logEnglish(_ core: String, _ result: String, via source: String) {
        AppLogger.shared.log("🔤 [DictEdit] Anh \(core) ⇒ \(result) (\(source))")
    }

    /// Các mảnh không rỗng, tách theo dấu ngăn tên và khoảng trắng (cả khoảng trắng toàn khổ).
    private static func pieces(of text: String) -> [Word] {
        let word = Word(text.trimmingCharacters(in: .whitespacesAndNewlines))
        let breaks = LocalNameFilterProperNames.separators.union([0x20, 0x3000])
        return word.scalars.split { breaks.contains($0) }.map { Word(scalars: Array($0)) }
    }
}

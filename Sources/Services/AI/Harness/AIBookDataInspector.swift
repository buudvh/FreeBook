import Foundation

/// Cung cấp dữ liệu nội dung truyện và từ điển cho AI Agent Harness.
final class AIBookDataInspector: Sendable {
    static let shared = AIBookDataInspector()

    private init() {}

    /// Lấy danh sách các chương đã tải về (isCached = true) của cuốn sách.
    /// Truyền `fromChapterIndex` để chỉ lấy các chương từ vị trí đó trở đi (dùng cho quét "từ chương đang đọc").
    /// Truyền `limit` để chỉ lấy `limit` chương **đầu tiên** của phạm vi đó (`nil` hoặc ≤ 0 = không giới hạn).
    func fetchDownloadedChapters(
        bookId: String,
        fromChapterIndex: Int? = nil,
        limit: Int? = nil
    ) async -> [StoredChapterSnapshot] {
        guard let toc = try? await ChapterStore.shared.fetchOrderedTOC(bookId: bookId) else {
            return []
        }
        var result = toc.filter { $0.isCached && $0.length > 0 }
        if let from = fromChapterIndex {
            result = result.filter { $0.index >= from }
        }
        if let limit = limit, limit > 0 {
            result = Array(result.prefix(limit))
        }
        return result
    }

    /// Danh sách chương đã tải (chỉ số + tên hiển thị) cho sheet chọn phạm vi quét tên riêng (1.3.602) — nạp một lần
    /// khi mở sheet, mọi con số của sheet tính trên RAM từ danh sách này. Tên = `title` đã trim, rỗng thì `titleTrans`.
    /// `translatesTitles` / `convertsTraditionalToSimplified` (1.3.603, cấu hình Reader đang áp cho truyện): qua
    /// `ChineseTextPipeline.chapterTitle(_:storedTranslation:_:)` — đúng luật mục lục Reader (`BackgroundPagingWorker`):
    /// bật dịch ⇒ bản lưu `title_trans`, không có thì dịch sống; tắt dịch ⇒ tên đã chuyển phồn → giản (1.3.846). Chạy ngoài
    /// main thread (hàm `async` không gắn actor); bị huỷ (đóng sheet) thì thôi dịch phần còn lại.
    func nameScanChapters(
        bookId: String,
        translatesTitles: Bool = false,
        convertsTraditionalToSimplified: Bool = false
    ) async -> [AINameScanChapter] {
        let options = ChineseTextPipeline.Options(
            converts: convertsTraditionalToSimplified, translates: translatesTitles, dictionaryBookId: bookId
        )
        return await fetchDownloadedChapters(bookId: bookId).map { chapter in
            let title = chapter.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let fallback = chapter.titleTrans?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let raw = title.isEmpty ? fallback : title
            let shown = Task.isCancelled
                ? ChineseTextPipeline.convert(raw, converts: options.converts)
                : ChineseTextPipeline.chapterTitle(raw, storedTranslation: fallback, options)
            return AINameScanChapter(index: chapter.index, title: shown.isEmpty ? raw : shown, rawTitle: raw)
        }
    }

    /// Đọc nội dung (chưa dịch) từ file binary của một chương đã tải — chữ như Reader hiện: phồn → giản theo
    /// `convertsTraditional` (cờ Reader đã giải ba cấp, chạy cả khi tắt dịch — 1.3.846).
    func readRawChapterContent(
        bookId: String, snapshot: StoredChapterSnapshot, convertsTraditional: Bool = false
    ) async -> String? {
        guard snapshot.isCached, snapshot.length > 0 else { return nil }
        do {
            let raw = try await BookBinManager.shared.readChapterContent(
                bookId: bookId,
                offset: snapshot.offset,
                length: snapshot.length
            )
            return ChineseTextPipeline.normalizeChapter(raw, converts: convertsTraditional).content
        } catch {
            AppLogger.shared.log("❌ Lỗi đọc nội dung raw chương \(snapshot.index): \(error.localizedDescription)")
            return nil
        }
    }

    /// Đọc nội dung (chưa dịch) của một chương theo index.
    func readRawChapterContent(bookId: String, chapterIndex: Int, convertsTraditional: Bool = false) async -> String? {
        guard let toc = try? await ChapterStore.shared.fetchOrderedTOC(bookId: bookId),
              let chapter = toc.first(where: { $0.index == chapterIndex }) else {
            return nil
        }
        return await readRawChapterContent(bookId: bookId, snapshot: chapter, convertsTraditional: convertsTraditional)
    }

    /// Lấy danh sách các từ/tên riêng đã có trong từ điển riêng của truyện.
    func fetchExistingNamesInBook(bookId: String) -> [String] {
        let translateDir = TranslationManager.shared.translateDirectory
        let bookDir = translateDir.appendingPathComponent("books").appendingPathComponent(bookId)
        let txtUrl = bookDir.appendingPathComponent("Names.txt")
        return DictionaryTextFileStore.loadEntries(from: txtUrl).map { $0.key }
    }

    /// Nạp ngữ cảnh từ điển Name riêng và VietPhrase riêng của truyện (lọc ưu tiên theo nội dung chương hiện tại).
    func fetchBookDictionaryContext(bookId: String, currentRawText: String = "") -> String {
        let translateDir = TranslationManager.shared.translateDirectory
        let bookDir = translateDir.appendingPathComponent("books").appendingPathComponent(bookId)
        let namesUrl = bookDir.appendingPathComponent("Names.txt")
        let vpUrl = bookDir.appendingPathComponent("VietPhrase.txt")

        let names = DictionaryTextFileStore.loadEntries(from: namesUrl)
        let vps = DictionaryTextFileStore.loadEntries(from: vpUrl)

        guard !names.isEmpty || !vps.isEmpty else { return "" }

        var result = ""

        if !names.isEmpty {
            let relevantNames = names.filter { !currentRawText.isEmpty && currentRawText.contains($0.key) }
            let recentNames = Array(names.suffix(80))
            var combinedSet = Set<String>()
            var chosenNames: [(key: String, value: String)] = []

            for item in (relevantNames + recentNames) {
                if !combinedSet.contains(item.key) {
                    combinedSet.insert(item.key)
                    chosenNames.append(item)
                }
            }

            result += "\n\n[Từ điển Name riêng đã có của truyện (\(names.count) mục)]:\n"
            for item in chosenNames.prefix(100) {
                result += "- \(item.key) = \(item.value)\n"
            }
        }

        if !vps.isEmpty {
            let relevantVps = vps.filter { !currentRawText.isEmpty && currentRawText.contains($0.key) }
            let recentVps = Array(vps.suffix(80))
            var combinedSet = Set<String>()
            var chosenVps: [(key: String, value: String)] = []

            for item in (relevantVps + recentVps) {
                if !combinedSet.contains(item.key) {
                    combinedSet.insert(item.key)
                    chosenVps.append(item)
                }
            }

            result += "\n[Từ điển VietPhrase riêng đã có của truyện (\(vps.count) mục)]:\n"
            for item in chosenVps.prefix(100) {
                result += "- \(item.key) = \(item.value)\n"
            }
        }

        return result
    }

    /// Lấy tập hợp Name riêng và VP riêng của cuốn truyện dưới dạng Set để tra cứu nhanh O(1).
    func fetchBookDictionarySets(bookId: String) -> (names: Set<String>, vps: Set<String>) {
        let translateDir = TranslationManager.shared.translateDirectory
        let bookDir = translateDir.appendingPathComponent("books").appendingPathComponent(bookId)
        let namesUrl = bookDir.appendingPathComponent("Names.txt")
        let vpUrl = bookDir.appendingPathComponent("VietPhrase.txt")

        let names = DictionaryTextFileStore.loadEntries(from: namesUrl).map { $0.key }
        let vps = DictionaryTextFileStore.loadEntries(from: vpUrl).map { $0.key }
        return (Set(names), Set(vps))
    }

    /// Name / VP riêng của truyện dạng khoá → nghĩa (`Names.txt` / `VietPhrase.txt`) — trùng khoá ⇒ dòng sau thắng.
    func fetchBookDictionaryValues(bookId: String) -> (names: [String: String], vps: [String: String]) {
        let translateDir = TranslationManager.shared.translateDirectory
        let bookDir = translateDir.appendingPathComponent("books").appendingPathComponent(bookId)
        let names = DictionaryTextFileStore.loadEntries(from: bookDir.appendingPathComponent("Names.txt"))
        let vps = DictionaryTextFileStore.loadEntries(from: bookDir.appendingPathComponent("VietPhrase.txt"))
        return (
            Dictionary(names.map { ($0.key, $0.value) }, uniquingKeysWith: { _, last in last }),
            Dictionary(vps.map { ($0.key, $0.value) }, uniquingKeysWith: { _, last in last })
        )
    }

    /// Từ điển cho **một lượt** tra nhiều name (`decorateExtractedNames`): Name / VP riêng của truyện đọc một lần, từ điển
    /// chung chụp một lần (`TranslationDictionaryState.read()` — trước đây mỗi name ~6 lần khoá + chép bản chụp qua các
    /// thuộc tính của `TranslationManager`), từ điển gốc chưa nạp vào RAM thì đọc `.dat` trên đĩa **một lần** khi cần
    /// (trước đây `existsInBaseDictionary` hỏi file — và nạp lại cả `.dat` nếu có — cho **từng** name). "Name từ tiện ích"
    /// tạo một bộ cho cả lần lấy (mọi gói) thay vì đọc lại file riêng truyện mỗi gói. Dùng trên **một** luồng, trong một lượt.
    final class NameLookupContext {
        private let bookNames: [String: String]
        private let bookVPs: [String: String]
        private let global: TranslationDictionaryState.Global
        private lazy var diskBaseNames: TrieDictionary? = NameLookupContext.loadBaseFromDisk(fileName: "Names.dat")
        private lazy var diskBaseVietPhrase: TrieDictionary? = NameLookupContext.loadBaseFromDisk(fileName: "VietPhrase.dat")

        fileprivate init(bookNames: [String: String], bookVPs: [String: String], global: TranslationDictionaryState.Global) {
            self.bookNames = bookNames
            self.bookVPs = bookVPs
            self.global = global
        }

        /// Nghĩa thô của `word` (khớp trọn) ở lớp **Name** cao nhất có nó: riêng truyện › Chung › gốc (trừ từ đã xoá).
        /// `nil` = không có trong Name; `""` = có trong Name gốc nhưng từ điển gốc chưa nạp (không đọc được nghĩa).
        func nameMeaning(_ word: String) -> String? {
            if let value = bookNames[word] { return value }
            if let value = AIBookDataInspector.exactValue(global.customNames, word) { return value }
            guard !global.deletedNames.contains(word) else { return nil }
            if let loaded = global.names { return AIBookDataInspector.exactValue(loaded, word) }
            return AIBookDataInspector.exactValue(diskBaseNames, word) != nil ? "" : nil
        }

        /// Như `nameMeaning`, cho lớp **VietPhrase**: riêng truyện › Chung › gốc (trừ từ đã xoá).
        func vietPhraseMeaning(_ word: String) -> String? {
            if let value = bookVPs[word] { return value }
            if let value = AIBookDataInspector.exactValue(global.customVietPhrase, word) { return value }
            guard !global.deletedVietPhrase.contains(word) else { return nil }
            if let loaded = global.vietPhrase { return AIBookDataInspector.exactValue(loaded, word) }
            return AIBookDataInspector.exactValue(diskBaseVietPhrase, word) != nil ? "" : nil
        }

        /// Như nhánh "chưa nạp" của `TranslationManager.existsInBaseDictionary`, nhưng một lần cho cả lượt.
        private static func loadBaseFromDisk(fileName: String) -> TrieDictionary? {
            let url = TranslationManager.shared.translateDirectory.appendingPathComponent(fileName)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            let dat = DoubleArrayTrie()
            try? dat.load(from: url)
            return dat.isLoaded ? dat : nil
        }
    }

    /// Bộ tra cho một lượt — xem `NameLookupContext`. Chụp từ điển chung **lúc gọi**: tạo mới cho mỗi lượt tra, đừng giữ lâu.
    func nameLookupContext(bookId: String) -> NameLookupContext {
        let book = fetchBookDictionaryValues(bookId: bookId)
        let global = TranslationReadContext.current?.dictionaries ?? TranslationManager.shared.dictionaryState.read()
        return NameLookupContext(bookNames: book.names, bookVPs: book.vps, global: global)
    }

    /// Khớp **trọn** chuỗi: khớp dài nhất từ đầu dài đúng bằng chuỗi (đơn vị UTF-16, như `existsInBaseDictionary`).
    fileprivate static func exactValue(_ dictionary: TrieDictionary?, _ word: String) -> String? {
        guard let dictionary, let match = dictionary.findLongestMatch(text: word, startIndex: 0),
              match.length == word.utf16.count else { return nil }
        return match.value
    }

    /// Bổ sung trạng thái từ điển cho danh sách tên riêng trích xuất được (lọc name local + AI): cờ NE (có trong Name riêng /
    /// Chung / gốc), VP (có trong VietPhrase riêng / Chung / gốc) và `appliedMeaning` = vế đầu nghĩa đang áp dụng (Name
    /// thắng VP). Bỏ chọn **chỉ** name đã có mà trùng nghĩa (`AIExtractedName.isPreselectedForReview`, anh Bửu 2026-12-05:
    /// khác nghĩa thì "chọn luôn"); không tự tích — nơi gọi đặt ô tích ban đầu (thường tích hết).
    func decorateExtractedNames(names: [AIExtractedName], bookId: String) -> [AIExtractedName] {
        decorateExtractedNames(names: names, using: nameLookupContext(bookId: bookId))
    }

    /// Như trên với bộ tra có sẵn — nhiều danh sách cùng một lượt (các gói của "Name từ tiện ích") dùng chung một bộ.
    func decorateExtractedNames(names: [AIExtractedName], using lookup: NameLookupContext) -> [AIExtractedName] {
        names.map { item in
            var copy = item
            let orig = item.original.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !orig.isEmpty else { return copy }
            let nameValue = lookup.nameMeaning(orig)
            let vpValue = lookup.vietPhraseMeaning(orig)
            copy.hasInBookNames = nameValue != nil
            copy.hasInBookVP = vpValue != nil
            copy.appliedMeaning = (nameValue ?? vpValue).map { TranslateUtils.getFirstMeaning(of: $0) }
            if !copy.isPreselectedForReview {
                copy.isSelected = false
            }
            return copy
        }
    }
}

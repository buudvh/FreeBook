import SwiftUI

/// Dịch chữ của màn đọc diễn đàn / tin tức (plan 2026-12-10 đợt D, anh Bửu chọn "Dịch theo nguồn, chưa bôi đen"): cấu
/// hình **ba cấp** Truyện ⇒ Nguồn ⇒ Tất cả (`TranslationConfigSnapshot.isTranslationEnabled` + phồn → giản theo truyện,
/// từ điển riêng của sách), bộ dịch tiện ích nếu truyện chọn (`ExtensionTextTranslationStore`, `source: .chapterContent`
/// cho nội dung, `.detail` cho tên / người / tags).
///
/// Bản QT của từng khối được nhớ trong RAM theo khoá cấu hình (`SyncKey`) — danh sách bài vẽ lại khi cuộn, không dịch
/// lại khối cũ. Màn gọi `sync()` ngoài `body` khi `syncKey` đổi.
@MainActor
@Observable
final class ForumNewsTextTranslator {
    struct SyncKey: Equatable {
        let revision: Int
        let bookId: String
    }

    let bookId: String
    let packageId: String
    let isChineseSourceHint: Bool?
    let content = ExtensionTextTranslationStore()
    let meta = ExtensionTextTranslationStore()

    private(set) var contentOptions: ChineseTextPipeline.Options = .passthrough
    private(set) var metaOptions: ChineseTextPipeline.Options = .passthrough
    @ObservationIgnored private var quickCache: [String: String] = [:]

    init(bookId: String, packageId: String, isChineseSourceHint: Bool?) {
        self.bookId = bookId
        self.packageId = packageId
        self.isChineseSourceHint = isChineseSourceHint
    }

    /// Đọc trong `body` ⇒ đổi cấu hình dịch / phồn → giản / bộ dịch ở bất kỳ cấp nào là màn gọi `sync()`.
    var syncKey: SyncKey {
        SyncKey(revision: TranslationDisplayRevision.shared.value, bookId: bookId)
    }

    func sync() {
        let snapshot = BookDisplayTranslation.sharedSnapshot()
        let translates = snapshot.isTranslationEnabled(bookId: bookId, packageId: packageId,
                                                       isChineseSourceHint: isChineseSourceHint)
        let options = BookDisplayTranslation.screenOptions(bookId: bookId, packageId: packageId, translates: translates)
        if options != contentOptions { quickCache = [:] }
        contentOptions = options
        metaOptions = options
        content.update(options: options, request: ChineseTextExtensionTranslator.request(
            bookId: bookId, packageId: packageId, options: options, source: .chapterContent
        ))
        meta.update(options: options, request: ChineseTextExtensionTranslator.request(
            bookId: bookId, packageId: packageId, options: options, source: .detail
        ))
    }

    /// Chữ của một khối nội dung (đoạn, tiêu đề, ô bảng, chú thích ảnh…).
    func contentText(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, contentOptions.converts || contentOptions.translates else { return raw }
        let quick = quickCache[raw] ?? {
            let value = ChineseTextExtensionTranslator.quickTranslation(raw, kind: .content, options: contentOptions)
            if quickCache.count > 4000 { quickCache = [:] }
            quickCache[raw] = value
            return value
        }()
        guard content.request != nil else { return quick }
        return content.text(raw, kind: .content, quick: quick)
    }

    /// Tên chủ đề / bài, tên người, chức danh, tags, tên nguồn.
    func metaText(_ raw: String) -> String {
        guard !raw.isEmpty, metaOptions.converts || metaOptions.translates else { return raw }
        return meta.text(raw, kind: .meta)
    }
}

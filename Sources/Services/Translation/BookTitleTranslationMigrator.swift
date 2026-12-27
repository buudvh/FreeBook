import Foundation
import SwiftData

/// Backfill `titleTrans`/`authorTrans` cho những sách chưa có bản dịch (`needsTranslation`: còn trống hoặc còn chữ Hán).
///
/// Chạy mỗi lần mở app sau khi từ điển đã nạp xong, và khi từ điển vừa được tải / nhập giữa phiên
/// (`BookTitleTranslationStartupModifier`). Sách đã dịch đủ thì bỏ qua. Hai cột này phục vụ tìm kiếm và không phụ thuộc trạng thái
/// toggle dịch (luôn lưu tên đã dịch/phương âm để search bất kể bật/tắt).
///
/// Từ 1.3.846 hai cột tính **sau** bước phồn → giản theo cấu hình của truyện (`searchTranslations`): đổi phồn → giản ở
/// popup dịch thì tính lại cho các truyện vừa đổi (`refresh(bookIds:container:)`), cộng một lượt một lần lúc mở app cho
/// truyện đang bật phồn → giản (`convertMigrationDoneKey`).
public enum BookTitleTranslationMigrator {
    /// Cờ lượt một lần sau 1.3.846: tính lại hai cột cho truyện đang bật phồn → giản (trước đó tính không chuyển).
    static let convertMigrationDoneKey = "bookTitleTransConvertMigrationV1"

    public static func runIfNeeded(container: ModelContainer) async {
        // Chỉ dịch được khi từ điển VietPhrase đã sẵn sàng; nếu chưa thì bỏ qua,
        // lần mở app kế tiếp sẽ chạy lại.
        guard TranslationManager.shared.isVietPhraseLoaded else { return }

        let backfill = BookTitleTranslationBackfill(container: container)
        await backfill.backfill()

        // Xong (lưu được) mới ghi cờ ⇒ app tắt giữa chừng thì lần mở sau chạy lại (tính lại thừa vô hại).
        guard !UserDefaults.standard.bool(forKey: convertMigrationDoneKey) else { return }
        if await backfill.refresh(bookIds: nil), !Task.isCancelled {
            UserDefaults.standard.set(true, forKey: convertMigrationDoneKey)
        }
    }

    /// Tính lại hai cột cho các truyện vừa đổi phồn → giản (popup dịch — `TranslationTraditionalDraft`), trên
    /// `ModelContext` riêng như lượt backfill. Từ điển chưa nạp ⇒ bỏ qua (bản dịch sẽ chỉ là chữ Hán).
    public static func refresh(bookIds: [String], container: ModelContainer) async {
        guard !bookIds.isEmpty, TranslationManager.shared.isVietPhraseLoaded else { return }
        await BookTitleTranslationBackfill(container: container).refresh(bookIds: Set(bookIds))
    }

    /// Công thức **duy nhất** của `titleTrans` / `authorTrans`: **luôn** dịch / phiên âm (không theo công tắc dịch — cột để
    /// tìm), nhưng chuyển phồn → giản trước theo cấu hình của truyện (Truyện ⇒ Nguồn ⇒ Tất cả, `ChineseTextPipeline`) —
    /// cùng chữ với tên đang hiện khi bật phồn → giản. `config` chụp một lần cho cả lượt nhiều truyện.
    ///
    /// Có chữ Hán mà từ điển cần dùng chưa nạp ⇒ trả **rỗng**: hàm dịch lúc đó trả nguyên chữ Hán, lưu vào là tìm tên
    /// Việt không ra (khôi phục sao lưu trên máy mới thêm truyện trước khi có từ điển). Lượt backfill sau sẽ điền.
    static func searchTranslations(
        title: String,
        author: String,
        bookId: String,
        packageId: String?,
        in config: TranslationConfigSnapshot? = nil
    ) -> (title: String, author: String) {
        let snapshot = config ?? TranslationConfigStore.shared.snapshot()
        let options = ChineseTextPipeline.Options(
            converts: snapshot.convertsTraditional(bookId: bookId, packageId: packageId),
            translates: true,
            dictionaryBookId: bookId.isEmpty ? nil : bookId
        )
        let manager = TranslationManager.shared
        let canTranslateTitle = manager.vietPhraseDict != nil || !TranslateUtils.containsChinese(title)
        let canReadAuthor = !manager.phienAmMap.isEmpty || !TranslateUtils.containsChinese(author)
        return (
            canTranslateTitle ? ChineseTextPipeline.meta(title, options) : "",
            canReadAuthor ? ChineseTextPipeline.author(author, options) : ""
        )
    }

    /// Cột chưa có bản dịch: còn trống, hoặc còn chữ Hán (lưu lúc từ điển chưa nạp).
    static func needsTranslation(original: String, stored: String) -> Bool {
        !original.isEmpty && (stored.isEmpty || TranslateUtils.containsChinese(stored))
    }

    /// Cập nhật lại `titleTrans`/`authorTrans` cho một cuốn sách ngay khi mở từ
    /// Kệ sách / màn hình chi tiết — không chờ migration lần mở app kế tiếp.
    /// Bỏ qua nếu từ điển chưa load.
    ///
    /// Chỉ **gán** giá trị, việc `save()` thuộc `BookTransactionCoordinator.refreshTitleTranslations`
    /// (từ 1.3.334 tầng View không còn tự save nữa). Trả `true` khi có field thực sự đổi để caller
    /// khỏi mở transaction rỗng.
    @discardableResult
    public static func refreshTranslations(for book: Book, in config: TranslationConfigSnapshot? = nil) -> Bool {
        guard TranslationManager.shared.isVietPhraseLoaded else { return false }
        return assignSearchTranslations(to: book, in: config, onlyMissing: false)
    }

    /// Gán hai cột theo `searchTranslations`; `onlyMissing` ⇒ chỉ cột chưa có bản dịch (backfill). Tên / tác giả gốc rỗng thì bỏ qua
    /// (dịch ra vẫn rỗng). Trả `true` khi có cột đổi.
    @discardableResult
    static func assignSearchTranslations(to book: Book, in config: TranslationConfigSnapshot?, onlyMissing: Bool) -> Bool {
        let fillsTitle = !book.title.isEmpty
            && (!onlyMissing || needsTranslation(original: book.title, stored: book.titleTrans))
        let fillsAuthor = !book.author.isEmpty
            && (!onlyMissing || needsTranslation(original: book.author, stored: book.authorTrans))
        guard fillsTitle || fillsAuthor else { return false }
        let values = searchTranslations(
            title: book.title,
            author: book.author,
            bookId: book.bookId,
            packageId: book.extensionPackageId,
            in: config
        )
        var didChange = false
        if fillsTitle, !values.title.isEmpty, values.title != book.titleTrans {
            book.titleTrans = values.title
            didChange = true
        }
        if fillsAuthor, !values.author.isEmpty, values.author != book.authorTrans {
            book.authorTrans = values.author
            didChange = true
        }
        return didChange
    }
}

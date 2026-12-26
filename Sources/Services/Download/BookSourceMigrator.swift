import Foundation

/// Thiết lập theo `bookId` phải đi theo truyện khi đổi nguồn (bookId đổi): từ điển + rule riêng, phiên AI chat, trí nhớ
/// AI, phạm vi + điểm tiếp nối quét tên riêng, prompt quét tên Gần đây (`AINameScanPromptStore`), chế độ dịch riêng, bộ
/// dịch riêng (`TranslationEngineStore`), dấu trang + ghi chú (`BookAnnotationStore`), gói name tạm của Lọc name local
/// (`LocalNameFilterDraftStore`) + Lịch sử lọc (`LocalNameFilterHistoryStore`), công tắc "Ưu tiên tên Latin" / "Nới đoán tên Latin" (`LocalNameFilterLatinPreferenceStore`),
/// tiền tố / hậu tố + "Không phải name" riêng truyện của Lọc name local (`LocalNameFilterBookAffixStore`,
/// `LocalNameFilterBookBlocklistStore`), giọng riêng của TTS (`TTSBookVoiceStore`). Thêm
/// kho mới khoá theo `bookId` ⇒ thêm vào **cả hai** hàm.
///
/// Từ 1.3.689 tách hai bước: `copyBookScopedSettings` chỉ **chép** (không đụng bản cũ; truyện đích đã có bản riêng thì giữ
/// của đích), `removeBookScopedSettings` xoá bản của một truyện sau mốc chốt (hoặc của truyện mới khi lùi lại). Trước đây
/// chuyển rồi xoá ngay ⇒ app chết trước khi xoá truyện cũ thì truyện cũ mất hết thiết lập riêng.
/// Chép chương đã tải: `BookSourceChapterCopier`. Điều phối cả lượt: `BookSourceChangeCoordinator`.
public actor BookSourceMigrator {
    public static let shared = BookSourceMigrator()

    private init() {}

    /// Chặn đổi nguồn sang tiện ích **khác loại** (chữ/tranh/video): mục lục, tiến độ (`paragraphIndex` là đoạn /
    /// chỉ số ảnh / số giây) và chương đã tải không chuyển được giữa hai loại. Gọi **trước** mọi lệnh mạng.
    /// `static` (không thuộc actor) nên caller gọi đồng bộ.
    /// Tiện ích cũ đã gỡ và không còn trong catalog ⇒ không biết loại: bỏ qua phép so (không đoán là chữ).
    public static func ensureSameContentKind(oldPackageId: String, newPackageId: String) throws {
        guard let oldKind = ExtensionContentKind.resolveIfKnown(packageId: oldPackageId),
              let newKind = ExtensionContentKind.resolveIfKnown(packageId: newPackageId) else {
            AppLogger.shared.log("⚠️ [BookSourceMigrator] Không tra được loại nội dung (\(oldPackageId) → \(newPackageId)), bỏ qua kiểm tra cùng loại")
            return
        }
        guard oldKind == newKind else {
            let message = "Không thể đổi sang nguồn khác loại (chữ/tranh/video)"
            AppLogger.shared.log("❌ [BookSourceMigrator] \(message): \(oldKind.rawValue) → \(newKind.rawValue)")
            throw ExtensionManagerError.sourceResponse(message: message)
        }
    }

    /// Chép mọi thiết lập riêng của truyện cũ sang truyện đích. Không xoá gì; chạy lại nhiều lần cho cùng kết quả.
    public func copyBookScopedSettings(from oldBookId: String, to newBookId: String) async {
        guard oldBookId != newBookId else { return }
        await copyTranslationFiles(from: oldBookId, to: newBookId)
        AIChatHistoryStore.shared.copySessions(from: oldBookId, to: newBookId)
        BookAIMemoryStore.shared.copyMemory(from: oldBookId, to: newBookId)
        AINameScanScopeStore.shared.copy(from: oldBookId, to: newBookId)
        AINameScanPromptStore.shared.copy(from: oldBookId, to: newBookId)
        // Dấu trang + ghi chú (1.3.1040): gộp theo id, mục của truyện đích giữ nguyên; chương neo kèm link nên Reader tra
        // lại được ở nguồn mới.
        BookAnnotationStore.copy(from: oldBookId, to: newBookId)
        ReadingStatsStore.rename(from: oldBookId, to: newBookId) // dồn hẳn sang truyện mới, chép thì đếm hai lần
        await MainActor.run { BookAnnotationRepository.shared.invalidate(bookId: newBookId) }
        // Gói name tạm chưa lưu: gộp theo id, giữ 5 gói ghi gần nhất của truyện đích.
        LocalNameFilterDraftStore.copy(from: oldBookId, to: newBookId)
        // Lịch sử lọc: gộp theo id (= id gói tạm), mục của truyện đích giữ nguyên, không giới hạn số mục.
        LocalNameFilterHistoryStore.copy(from: oldBookId, to: newBookId)
        // Lần lấy name gần nhất của "Name từ tiện ích": truyện đích đã có thì giữ.
        NameSourceResultStore.copy(from: oldBookId, to: newBookId)
        // Loại theo sách của chủ đề / bài báo (item forum / news của tiện ích khác loại).
        ForumNewsBookKindStore.shared.copy(from: oldBookId, to: newBookId)
        // Dấu "phim ngắn nhiều tập" (detail `format: "short"`) — feed dọc.
        ShortDramaBookStore.shared.copy(from: oldBookId, to: newBookId)
        // Công tắc "Ưu tiên tên Latin" + "Nới đoán tên Latin" + "Ưu tiên tên Nhật" của Lọc name local (truyện đích đã có giá
        // trị riêng thì giữ).
        LocalNameFilterLatinPreferenceStore.shared.copy(from: oldBookId, to: newBookId)
        LocalNameFilterLatinPreferenceStore.loose.copy(from: oldBookId, to: newBookId)
        LocalNameFilterLatinPreferenceStore.japanese.copy(from: oldBookId, to: newBookId)
        // Điểm tiếp nối của Lọc name local: giữ nguyên chỉ số (chương đã tải chép theo đúng vị trí); đích đã có thì giữ.
        LocalNameFilterResumeStore.shared.copy(from: oldBookId, to: newBookId)
        // Tiền tố / hậu tố riêng truyện của Lọc name local: gộp theo khoá, mục truyện cũ thắng.
        LocalNameFilterBookAffixStore.suffixes.copy(from: oldBookId, to: newBookId)
        LocalNameFilterBookAffixStore.prefixes.copy(from: oldBookId, to: newBookId)
        // "Không phải name" riêng truyện: gộp theo cụm, ngày thêm của truyện cũ thắng.
        LocalNameFilterBookBlocklistStore.shared.copy(from: oldBookId, to: newBookId)
        // Giọng riêng của TTS (trình đọc + giọng + tốc độ): truyện đích đã có bản riêng thì giữ.
        TTSBookVoiceStore.shared.copy(from: oldBookId, to: newBookId)
        TTSMusicStore.shared.copy(from: oldBookId, to: newBookId) // nhạc nền riêng của truyện
        // Tên + tác giả người dùng tự sửa: trường truyện đích đã sửa thì giữ.
        BookInfoEditStore.shared.copy(from: oldBookId, to: newBookId)

        let oldOverride = TranslationConfigStore.shared.getBookOverride(bookId: oldBookId)
        if oldOverride != .inherited, TranslationConfigStore.shared.getBookOverride(bookId: newBookId) == .inherited {
            TranslationConfigStore.shared.setBookOverride(bookId: newBookId, mode: oldOverride)
        }
        // Bộ dịch (QT / tiện ích + ngôn ngữ) riêng của truyện.
        if let engine = TranslationEngineStore.shared.bookSelection(bookId: oldBookId),
           TranslationEngineStore.shared.bookSelection(bookId: newBookId) == nil {
            TranslationEngineStore.shared.setBookSelection(engine, bookId: newBookId)
        }
    }

    /// Xoá mọi thiết lập riêng của một truyện (truyện cũ sau mốc chốt, hoặc truyện mới khi lùi lại).
    public func removeBookScopedSettings(bookId: String) {
        // `bookId` rỗng / có "/" hay ".." ⇒ đường dẫn trỏ ra ngoài thư mục của truyện: không bao giờ xoá thư mục.
        let isSafeComponent = !bookId.isEmpty && !bookId.contains("/") && !bookId.contains("..")
        let dir = bookTranslationDirectory(bookId)
        if isSafeComponent, FileManager.default.fileExists(atPath: dir.path) {
            do {
                try FileManager.default.removeItem(at: dir)
            } catch {
                AppLogger.shared.log("❌ [BookSourceMigrator] Không xoá được từ điển/rule riêng của truyện: \(error.localizedDescription)")
            }
        }
        invalidateTranslationCaches(bookId: bookId)
        AIChatHistoryStore.shared.clearAllSessions(for: bookId)
        BookAIMemoryStore.shared.clearMemory(for: bookId)
        AINameScanScopeStore.shared.remove(bookId: bookId)
        AINameScanPromptStore.shared.remove(bookId: bookId)
        BookAnnotationStore.delete(bookId: bookId)
        Task { @MainActor in
            BookAnnotationRepository.shared.invalidate(bookId: bookId)
            PinnedBookOrderStore.shared.remove(bookId: bookId) // thứ tự tự xếp của nhóm ghim trên Kệ
        }
        LocalNameFilterDraftStore.deleteAll(bookId: bookId)
        LocalNameFilterHistoryStore.deleteAll(bookId: bookId)
        NameSourceResultStore.delete(bookId: bookId)
        ForumNewsBookKindStore.shared.remove(bookId: bookId)
        ShortDramaBookStore.shared.remove(bookId: bookId)
        ForumThreadPageStore.shared.remove(bookId: bookId)
        LocalNameFilterLatinPreferenceStore.shared.remove(bookId: bookId)
        LocalNameFilterLatinPreferenceStore.loose.remove(bookId: bookId)
        LocalNameFilterLatinPreferenceStore.japanese.remove(bookId: bookId)
        LocalNameFilterResumeStore.shared.remove(bookId: bookId)
        LocalNameFilterBookAffixStore.suffixes.remove(bookId: bookId)
        LocalNameFilterBookAffixStore.prefixes.remove(bookId: bookId)
        LocalNameFilterBookBlocklistStore.shared.remove(bookId: bookId)
        TTSBookVoiceStore.shared.remove(bookId: bookId)
        TTSMusicStore.shared.remove(bookId: bookId)
        BookInfoEditStore.shared.remove(bookId: bookId)
        if TranslationConfigStore.shared.getBookOverride(bookId: bookId) != .inherited {
            TranslationConfigStore.shared.setBookOverride(bookId: bookId, mode: .inherited)
        }
        if TranslationEngineStore.shared.bookSelection(bookId: bookId) != nil {
            TranslationEngineStore.shared.setBookSelection(nil, bookId: bookId)
        }
    }

    /// File dưới `translate/books/<bookId>/`: chép từng file, file truyện đích đã có thì giữ — **trừ** từ điển riêng
    /// (`VietPhrase.txt`, `Names.txt`): truyện đích (dùng lại truyện có sẵn, đổi nguồn lần hai) đã có thì **gộp** (1.3.946):
    /// mục của truyện cũ thắng khi trùng từ (bản đang dùng), mục chỉ truyện đích có giữ nguyên. Trước đây "đã có thì giữ"
    /// làm VP / Name riêng thêm ở truyện cũ biến mất cùng truyện cũ.
    private func copyTranslationFiles(from oldBookId: String, to newBookId: String) async {
        let oldDir = bookTranslationDirectory(oldBookId)
        let newDir = bookTranslationDirectory(newBookId)
        guard FileManager.default.fileExists(atPath: oldDir.path) else { return }

        try? FileManager.default.createDirectory(at: newDir, withIntermediateDirectories: true)
        for name in TranslationManager.bookScopedMigrationFiles {
            let oldFile = oldDir.appendingPathComponent(name)
            let newFile = newDir.appendingPathComponent(name)
            guard FileManager.default.fileExists(atPath: oldFile.path) else { continue }
            if FileManager.default.fileExists(atPath: newFile.path) {
                guard TranslationManager.bookScopedDictionaryTextFiles.contains(name) else { continue }
                do {
                    try await TranslationDictionaryWriter.shared.importEntries(
                        from: oldFile, isName: name == "Names.txt", bookId: newBookId, mode: .overwriteExisting
                    )
                    AppLogger.shared.log("[BookSourceMigrator] Gộp \(name) của truyện cũ vào truyện đích")
                } catch {
                    AppLogger.shared.log("❌ [BookSourceMigrator] Không gộp được \(name) sang truyện mới: \(error.localizedDescription)")
                }
                continue
            }
            do {
                try FileManager.default.copyItem(at: oldFile, to: newFile)
            } catch {
                AppLogger.shared.log("❌ [BookSourceMigrator] Không chép được \(name) sang truyện mới: \(error.localizedDescription)")
            }
        }
        invalidateTranslationCaches(bookId: newBookId)
    }

    private func bookTranslationDirectory(_ bookId: String) -> URL {
        TranslationManager.shared.translateDirectory
            .appendingPathComponent("books")
            .appendingPathComponent(bookId)
    }

    private func invalidateTranslationCaches(bookId: String) {
        QuickTranslationRuleBookStore.shared.invalidate(bookId: bookId)
        QuickTranslationRuleDisableStore.shared.invalidateCache(for: .book(bookId))
    }
}

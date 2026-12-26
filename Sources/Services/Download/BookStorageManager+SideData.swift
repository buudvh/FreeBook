import Foundation

extension BookStorageManager {
    /// Dữ liệu nhỏ theo `bookId` ngoài file nội dung (gọi ở bước dọn file của hai lối xoá truyện, sau khi DB đã lưu):
    /// trạng thái nguồn Legado + dấu trang / ghi chú (1.3.1040, `BookAnnotationStore`) + gói name tạm của Lọc name local
    /// (`LocalNameFilterDraftStore`) + Lịch sử lọc (`LocalNameFilterHistoryStore`) + công tắc "Ưu tiên tên Latin" / "Nới" (`LocalNameFilterLatinPreferenceStore`) + tiền tố / hậu
    /// tố + "Không phải name" riêng truyện (`LocalNameFilterBookAffixStore`, `LocalNameFilterBookBlocklistStore`) + giọng riêng
    /// của TTS (`TTSBookVoiceStore`) — mấy thứ
    /// sau chỉ là khoá `UserDefaults`. Xoá lỗi ⇒ vào hàng đợi xoá lại như file vật lý khác; Dọn rác cũng bắt file của truyện không còn
    /// trong thư viện.
    nonisolated static func deleteBookSideData(bookId: String) async {
        await deleteLegadoState(bookId: bookId)
        if !BookAnnotationStore.delete(bookId: bookId) {
            await MainActor.run {
                BookStorageManager.shared.enqueueFailedDeletion(path: BookAnnotationStore.fileURL(bookId: bookId).path)
            }
        }
        if !LocalNameFilterDraftStore.deleteAll(bookId: bookId) {
            await MainActor.run {
                BookStorageManager.shared.enqueueFailedDeletion(path: LocalNameFilterDraftStore.fileURL(bookId: bookId).path)
            }
        }
        if !LocalNameFilterHistoryStore.deleteAll(bookId: bookId) {
            await MainActor.run {
                BookStorageManager.shared.enqueueFailedDeletion(path: LocalNameFilterHistoryStore.fileURL(bookId: bookId).path)
            }
        }
        // Lần lấy name gần nhất của "Name từ tiện ích" (`NameSourceResultStore`).
        if !NameSourceResultStore.delete(bookId: bookId) {
            await MainActor.run {
                BookStorageManager.shared.enqueueFailedDeletion(path: NameSourceResultStore.fileURL(bookId: bookId).path)
            }
        }
        // Công tắc "Ưu tiên tên Latin" + "Nới đoán tên Latin" + "Ưu tiên tên Nhật" của Lọc name local (UserDefaults, không
        // có file).
        LocalNameFilterLatinPreferenceStore.shared.remove(bookId: bookId)
        LocalNameFilterLatinPreferenceStore.loose.remove(bookId: bookId)
        LocalNameFilterLatinPreferenceStore.japanese.remove(bookId: bookId)
        // Điểm tiếp nối của Lọc name local (UserDefaults).
        LocalNameFilterResumeStore.shared.remove(bookId: bookId)
        // Tiền tố / hậu tố riêng truyện của Lọc name local (UserDefaults).
        LocalNameFilterBookAffixStore.suffixes.remove(bookId: bookId)
        LocalNameFilterBookAffixStore.prefixes.remove(bookId: bookId)
        // Loại theo sách + trang đã biết của chủ đề diễn đàn (UserDefaults).
        ForumNewsBookKindStore.shared.remove(bookId: bookId)
        // Dấu "phim ngắn nhiều tập" (UserDefaults).
        ShortDramaBookStore.shared.remove(bookId: bookId)
        ForumThreadPageStore.shared.remove(bookId: bookId)
        // "Không phải name" riêng truyện (UserDefaults).
        LocalNameFilterBookBlocklistStore.shared.remove(bookId: bookId)
        // Giọng riêng của TTS (UserDefaults). Đang áp truyện này thì lần rời truyện chỉ trả khoá chung, không tạo lại.
        TTSBookVoiceStore.shared.remove(bookId: bookId)
        TTSMusicStore.shared.remove(bookId: bookId) // nhạc nền riêng của truyện
        // Tên / tác giả / bìa tự sửa (UserDefaults).
        BookInfoEditStore.shared.remove(bookId: bookId)
        await MainActor.run {
            BookAnnotationRepository.shared.invalidate(bookId: bookId)
            // Thứ tự tự xếp của nhóm ghim trên Kệ (UserDefaults, ghi trên main).
            PinnedBookOrderStore.shared.remove(bookId: bookId)
        }
    }
}

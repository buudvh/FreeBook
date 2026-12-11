import Foundation

/// Phiên "đang mở Cài đặt TTS" (1.3.897): mở màn thì tạm dừng đọc, **chỉ khi màn đóng thật** mới đọc tiếp với cấu
/// hình mới.
///
/// Trước đây `TTSSettingsView.onDisappear` gọi thẳng `resumeAfterSettings()`. Nhưng `onDisappear` chạy cả khi một trang
/// con được đẩy lên trên (Cài đặt VieNeu, NghiTTS, từ điển…) hoặc khi chuyển sang tab khác, nên TTS tự đọc lại dù sheet
/// / trang Cài đặt TTS vẫn đang mở. Lần hiện lại sau đó còn gọi `prepareForSettings()` lần hai, ghi đè ảnh chụp cấu
/// hình lúc mở ⇒ đóng màn thì không thấy thay đổi đã làm trước khi vào trang con.
///
/// Giờ một cờ chung, gọi bao nhiêu lần cũng như một (idempotent):
/// - `begin()` ở `onAppear` của `TTSSettingsView`: lần đầu mới dừng + chụp cấu hình; hiện lại sau trang con / đổi tab
///   thì bỏ qua.
/// - `finish()` ở mọi lối **đóng thật**:
///   - dạng **toàn màn** từ "Giọng đọc" của sheet nghe (sheet trước 2026-12-05): `onDisappear` của vỏ `TTSSettingsSheet`
///     (1.3.907; vỏ chỉ biến mất khi màn đóng thật, mọi lối
///     mở đều đi qua nó; `TTSSettingsSheetHost` có thêm `onDismiss` đã gỡ cùng nút ⚙ của sheet Hẹn giờ cũ, 2026-12-05);
///   - dạng **trang** ở tab Cài đặt: `TTSSettingsView.onDisappear` khi `isPresented == false` (bị gỡ khỏi stack);
///   - `onAppear` của `TTSSettingsHubView` và trang gốc Cài đặt, phòng khi bị pop thẳng về gốc.
///
/// Màn Cài đặt TTS đẩy ở tab Cài đặt mà người dùng sang tab khác, bật đọc **truyện / chương khác** rồi mới quay lại đóng
/// ⇒ `finish()` không đọc tiếp kiểu "quay về đoạn đã lưu" (sẽ nhảy về vị trí của phiên cũ), chỉ khép phiên.
@MainActor
enum TTSSettingsPauseSession {
    private static var isPending = false
    private static var pendingBookId = ""
    private static var pendingChapterIndex = -1
    /// Mức Âm lượng của trình đọc chính lúc mở (1.3.1285) — đóng mà khác ⇒ nạp lại đoạn kế đã nạp sẵn theo mức mới.
    private static var pendingVolumeFactor: Float = 1

    static func begin(caller: String = "TTSSettingsView") {
        let manager = TTSManager.shared
        if isPending {
            // Phiên đang mở và TTS đứng yên ⇒ chỉ là hiện lại sau trang con / đổi tab: không dừng lần nữa.
            // Phiên "đang mở" mà TTS lại đang đọc ⇒ phiên cũ đã đóng mà không ai báo (1.3.905: sheet mở từ đĩa nghe) ⇒
            // mở phiên mới để **mở Cài đặt là luôn dừng** (1.3.907).
            guard manager.isPlaying else { return }
            AppLogger.shared.log("[TTSSettings] Phiên cũ chưa được báo đóng mà TTS đang đọc ⇒ mở phiên mới (\(caller))")
        }
        isPending = true
        pendingBookId = manager.playingBookId
        pendingChapterIndex = manager.playingChapterIndex
        pendingVolumeFactor = TTSOfflineVolumeSettings.factor(forTool: manager.tool)
        AppLogger.shared.log("[TTSSettings] Mở cài đặt (\(caller)): tạm dừng, đang đọc=\(manager.isPlaying)")
        manager.prepareForSettings()
    }

    static func finish(caller: String) {
        guard isPending else { return }
        isPending = false
        let manager = TTSManager.shared
        if manager.playingBookId != pendingBookId || manager.playingChapterIndex != pendingChapterIndex {
            AppLogger.shared.log("[TTSSettings] Đóng cài đặt (\(caller)): TTS đã sang truyện/chương khác ⇒ không đọc tiếp đoạn cũ")
            return
        }
        // Tự lưu cấu hình tiện ích TTS (nếu có thay đổi) trước khi đọc tiếp — như `onDisappear` cũ.
        if TTSManager.isExtensionTool(manager.tool),
           let ext = ExtensionLibraryRepository.shared.catalog.first(where: { $0.packageId == manager.tool }),
           manager.extensionConfigJson != ext.configJson {
            manager.extensionConfigJson = ext.configJson
        }
        AppLogger.shared.log("[TTSSettings] Đóng cài đặt (\(caller)): đọc tiếp với cấu hình mới")
        manager.resumeAfterSettings()
        if TTSOfflineVolumeSettings.factor(forTool: manager.tool) != pendingVolumeFactor {
            manager.reloadPreparedNextAfterVolumeChange()
        }
    }
}

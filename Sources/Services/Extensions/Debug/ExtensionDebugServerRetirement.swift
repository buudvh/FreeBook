import Foundation

/// Dọn phần còn sót của **Debug Server (LAN)** đã gỡ ở 1.3.1263 (anh Bửu: "dọn luôn debug server LAN đi"): máy chủ
/// WebSocket cho VS Code, bộ chạy thử, kho nháp `extension-drafts/` và cài nháp đều đã xoá khỏi app.
///
/// Gọi mỗi lần mở app (chỗ trước đây xoá nháp + bật lại server, `MainTabView`), trên task nền: xoá ba khoá cài đặt
/// cũ (`extDebugServerEnabled`, `extDebugServerPort`, `extDebugAutoApproveInstall`) và thư mục nháp
/// `applicationSupportDirectory/extension-drafts/` nếu còn (trước đây chỉ bị xoá khi tắt server / mở app). Cả hai
/// việc rẻ và tự dừng khi không còn gì — không cần cờ "đã dọn".
///
/// Giữ lại: lớp phát trace của `JSExecutor` (`ExtensionDebugEventSink` + `Event` / `EventHub` / `Session` /
/// `SourceLocation`, sink luôn `nil` ở production) và `ExtensionDebugRedactor` (Legado chẩn đoán còn dùng), cùng hằng
/// `Extension.installOriginDebugServer` cho bản ghi tiện ích cũ từng cài qua server.
enum ExtensionDebugServerRetirement {
    private static let leftoverDefaultsKeys = ["extDebugServerEnabled", "extDebugServerPort", "extDebugAutoApproveInstall"]

    static func removeLeftovers() {
        let defaults = UserDefaults.standard
        for key in leftoverDefaultsKeys where defaults.object(forKey: key) != nil {
            defaults.removeObject(forKey: key)
        }
        let fileManager = FileManager.default
        guard let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        let drafts = support.appendingPathComponent("extension-drafts", isDirectory: true)
        guard fileManager.fileExists(atPath: drafts.path) else { return }
        do {
            try fileManager.removeItem(at: drafts)
            AppLogger.shared.log("🧹 [DebugServerRetirement] Đã xoá thư mục nháp extension-drafts còn sót")
        } catch {
            AppLogger.shared.log("❌ [DebugServerRetirement] Không xoá được extension-drafts: \(error.localizedDescription)")
        }
    }
}

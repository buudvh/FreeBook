import Foundation
import Observation

/// Nút hub **nháy** khi mục "Cần xem" của sheet hub có tin (1.3.1410, anh Bửu chọn "Nút hub nháy" — như khi có việc đang
/// chạy, tới khi tin được xử lý hoặc ẩn). Tin của mục đó (`FloatingHubNoticeSection`):
/// - bản app mới chưa xem thay đổi (`AppUpdateRepository.needsAttention` — mở trang thay đổi, bấm × hay "Bỏ qua bản này"
///   là thôi nháy);
/// - truyện mất nguồn đang chờ hỏi mà chưa bấm ×, hoặc đang chuyển (`MissingSourceRebindCoordinator`);
/// - file trình duyệt tải xong đang chờ cài / nhập / lưu (1.3.1421, `BrowserDownloadHeldStore`);
/// - lượt chuyển có truyện lỗi mới chưa xem ở trang kết quả (1.3.1413, `hasUnseenFailure`).
///
/// Các nguồn là `@Observable` (không có publisher Combine như các nguồn khác của reader) ⇒ theo dõi bằng
/// `withObservationTracking`, chỉ phát khi **bit** đổi; `refresh()` vẫn chặn snapshot trùng.
extension FloatingHubPresentationReader {
    /// Đọc trong `withObservationTracking` ⇒ mỗi thuộc tính đọc ở đây là một nguồn báo đổi.
    static func currentHasNotice() -> Bool {
        let rebind = MissingSourceRebindCoordinator.shared
        return AppUpdateRepository.shared.needsAttention
            || rebind.isRunning
            || (!rebind.pending.isEmpty && !rebind.isNoticeDismissed)
            || rebind.hasUnseenFailure
            || !BrowserDownloadHeldStore.shared.files.isEmpty
    }

    /// `withObservationTracking` chỉ báo một lần ⇒ gắn lại sau mỗi lần báo; tính lại ở lượt main kế tiếp (lúc báo, giá trị
    /// mới chưa được gán).
    func observeNotices() {
        let current = withObservationTracking {
            Self.currentHasNotice()
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.observeNotices()
            }
        }
        guard current != hasNotice else { return }
        hasNotice = current
        refresh()
    }
}

import SwiftUI

/// Khối **"Đang chạy"** của `NotificationInboxView`: tiến độ nhập / tải / xuất truyện (vẽ ở
/// `NotificationInboxView+StoryTasks.swift`), sao lưu/khôi phục và tải model, ghim ở **đầu danh sách**
/// (ngoài nhóm theo ngày).
///
/// ## Vì sao ghim trên cùng, không nhập vào nhóm theo ngày
/// Hai card "Gộp VietPhrase" và "Phiên âm lại" nằm trong nhóm ngày vì chúng có **file kết quả trên đĩa** —
/// chúng là *lịch sử*. Dòng sao lưu/khôi phục và tải model là trạng thái của **một** lượt (lượt mới thay lượt
/// cũ) nên ghim ở đầu, không gán mốc ngày. Ghim ở đầu cũng tránh phải thêm case vào enum `InboxItem` —
/// `NotificationInboxView.swift` đang sát trần 400 dòng.
///
/// ## Còn qua lần mở app sau (1.3.1412)
/// Trước 1.3.1412 hai dòng này chỉ sống trong phiên (người dùng chốt 2026-10-07). Anh Bửu 2026-12-23 đổi ý:
/// "anh muốn xem được mọi thứ kể cả khi tắt app mở lại" ⇒ `BackupCoordinator` và `ModelDownloadCenter` tự ghi
/// trạng thái vào `notification_inbox/` lúc đổi trạng thái; lượt đang chạy mà app tắt hiện lại thành dòng lỗi
/// "Bị dừng giữa chừng vì app đã tắt" chờ "Bỏ qua".
///
/// ## Không chạm đĩa trong `body`
/// Mọi con số đến từ `@Published` **đã nằm trong RAM** (`BackupCoordinator.progress`,
/// `ModelDownloadCenter.entries`, `DownloadManager.tasks`, `BookImportProgressCenter.entry`). Không đọc file,
/// không đếm lại — cùng nguyên tắc đã trả giá ở 1.3.448.
///
/// ## Vì sao là extension + struct **lồng**
/// Trần "1 type chính / file" của `check_architecture.py`: khai `ActivityRows` ở top level file này là một
/// vi phạm mới. Struct lồng trong extension không bị tính (cùng khuôn `RephoneticizeCard`).
extension NotificationInboxView {

    /// Có gì để ghim không. Dùng cho `body` của file chính: màn Thông báo đang mở mà chỉ có tiến độ
    /// (không có chương mới, không có toast) thì vẫn phải hiện **danh sách**, không được hiện màn rỗng.
    ///
    /// **Không** `private`: gọi từ `NotificationInboxView.swift` — `private` của Swift giới hạn theo file.
    var hasActivity: Bool {
        BackupCoordinator.shared.progress.isInboxVisible
            || !ModelDownloadCenter.shared.entries.isEmpty
            || BookImportProgressCenter.shared.isRunning
            || DownloadManager.shared.hasActiveTasks
            || !BrowserDownloadSession.shared.items.isEmpty
            || !BrowserDownloadSession.shared.failures.isEmpty
    }

    /// Hàng tiến độ ghim ở đầu danh sách. Trả về **rỗng** khi không có việc gì đang chạy hay vừa xong.
    @ViewBuilder
    func activityRows() -> some View {
        ActivityRows()
    }

    /// Quan sát hai singleton và vẽ hàng tương ứng. Tách thành struct riêng để **chỉ khối này** vẽ lại khi
    /// tiến độ nhích, thay vì kéo cả `NotificationInboxView` (đang `@Query` toàn bộ `Book`) vẽ lại theo.
    struct ActivityRows: View {
        @ObservedObject private var backup = BackupCoordinator.shared
        @ObservedObject private var downloads = ModelDownloadCenter.shared

        var body: some View {
            // Khối truyện tự observe `DownloadManager` (~10 nhịp/giây khi đang tải) nên không kéo hai hàng
            // dưới vẽ lại theo.
            StoryActivityRows()
            BrowserDownloadRows()

            if backup.progress.isInboxVisible {
                BackupActivityRow(progress: backup.progress, isRestore: backup.progressIsRestore) {
                    backup.dismissProgress()
                }
            }

            ForEach(downloads.entries) { entry in
                DownloadActivityRow(entry: entry) {
                    downloads.dismiss(entry.id)
                }
            }
        }
    }

    /// Một lượt sao lưu **hoặc** khôi phục. Hai việc dùng chung `BackupCoordinator.progress` nên chung một
    /// hàng; nhãn phân biệt bằng `BackupCoordinator.progressIsRestore` — **không** bằng `progress.isRestore`, cờ đó
    /// về `false` ở pha xong / lỗi nên lượt khôi phục vừa xong từng hiện nhầm "Sao lưu dữ liệu".
    struct BackupActivityRow: View {
        let progress: BackupProgress
        let isRestore: Bool
        let onDismiss: () -> Void

        var body: some View {
            HStack(alignment: .top, spacing: 12) {
                icon.frame(width: 28)

                VStack(alignment: .leading, spacing: 6) {
                    Text(isRestore ? "Khôi phục dữ liệu" : "Sao lưu dữ liệu")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)

                    Text(progress.message)
                        .font(.footnote)
                        .foregroundStyle(isFailed ? Color.red : Color.secondary)
                        .lineLimit(2)

                    if progress.isActive {
                        ProgressView(value: progress.fraction)
                    } else {
                        ActivityDismissButton(action: onDismiss)
                    }
                }
            }
            .padding(.vertical, 2)
        }

        private var isFailed: Bool { progress.phase == .failed }

        /// Nhấp nháy khi đang chạy để hàng "sống"; `symbolEffect(.pulse)` do hệ thống lo, không tốn vòng
        /// lặp vẽ nào (iOS 17 — đúng deployment target của app).
        @ViewBuilder
        private var icon: some View {
            if progress.isActive {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .foregroundStyle(Color.blue)
                    .font(.title3)
                    .symbolEffect(.pulse, options: .repeating)
            } else if isFailed {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.orange)
                    .font(.title3)
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.green)
                    .font(.title3)
            }
        }
    }

    /// Một lượt tải model: NghiTTS (mỗi giọng một hàng) hoặc VieNeu (model lõi / gói graph nhân bản).
    struct DownloadActivityRow: View {
        let entry: ModelDownloadCenter.Entry
        let onDismiss: () -> Void

        var body: some View {
            HStack(alignment: .top, spacing: 12) {
                icon.frame(width: 28)

                VStack(alignment: .leading, spacing: 6) {
                    Text(entry.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(entry.message.isEmpty ? "Đang tải…" : entry.message)
                        .font(.footnote)
                        .foregroundStyle(entry.state.isFailed ? Color.red : Color.secondary)
                        .lineLimit(2)

                    if entry.state.isRunning {
                        ProgressView(value: entry.fraction)
                    } else {
                        ActivityDismissButton(action: onDismiss)
                    }
                }
            }
            .padding(.vertical, 2)
        }

        @ViewBuilder
        private var icon: some View {
            if entry.state.isRunning {
                Image(systemName: "arrow.down.circle")
                    .foregroundStyle(Color.teal)
                    .font(.title3)
                    .symbolEffect(.pulse, options: .repeating)
            } else if entry.state.isFailed {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.orange)
                    .font(.title3)
            } else {
                Image(systemName: "tray.and.arrow.down.fill")
                    .foregroundStyle(Color.teal)
                    .font(.title3)
            }
        }
    }

    /// Nút "Bỏ qua" của **dòng kết quả**. Không có `swipeActions` cho hàng tiến độ: một cú vuốt không nên
    /// xoá mất dấu vết của lượt khôi phục vừa chạy — phải là hành động tường minh, cùng lý do đã ghi ở
    /// `NotificationInboxView+Rephoneticize.swift`.
    struct ActivityDismissButton: View {
        let action: () -> Void

        var body: some View {
            Button(role: .destructive, action: action) {
                Text("Bỏ qua")
            }
            .buttonStyle(.bordered)
            .font(.footnote)
        }
    }
}

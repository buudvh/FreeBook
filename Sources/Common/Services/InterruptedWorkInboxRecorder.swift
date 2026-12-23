import Foundation

/// Lúc mở app: ghi vào nhật ký của màn Thông báo những việc tải / xuất / nhập truyện **bị cắt vì app tắt** ở lần chạy trước
/// (1.3.1412). Các việc này báo kết quả bằng toast, mà app tắt giữa chừng thì không có toast nào ⇒ trước đây chúng biến mất
/// không dấu vết.
///
/// Chỉ thêm dòng (chưa đọc), **không** hiện toast: mở app mà bật vài toast lỗi liên tiếp là phiền. Ghi thẳng qua
/// `NotificationInboxManager`.
@MainActor
enum InterruptedWorkInboxRecorder {
    /// `downloads` = giá trị trả về của `DownloadManager.initialize` (rỗng khi màn gốc chỉ dựng lại).
    static func record(downloads: [DownloadTask]) {
        // Tác vụ đang chạy mỗi cái một dòng; tác vụ đang chờ gộp một dòng — hàng đợi có thể dài hàng chục truyện.
        let running = downloads.filter { $0.status == .running }
        let pending = downloads.filter { $0.status == .pending }
        let inbox = NotificationInboxManager.shared

        if pending.count == 1, let task = pending.first {
            inbox.record(message: interruptedMessage(for: task), type: .error)
        } else if pending.count > 1 {
            inbox.record(
                message: "\(pending.count) tác vụ đang chờ bị dừng vì app đã tắt. Thử lại ở mục Tải xuống.",
                type: .error
            )
        }
        for task in running {
            inbox.record(message: interruptedMessage(for: task), type: .error)
        }
        if let interrupted = BookImportProgressCenter.shared.takeInterruptedImport() {
            inbox.record(
                message: "Nhập truyện '\(interrupted.title)' bị dừng giữa chừng vì app đã tắt. "
                    + "Truyện trên Kệ có thể thiếu nội dung, hãy xoá rồi nhập lại.",
                type: .error
            )
        }
    }

    private static func interruptedMessage(for task: DownloadTask) -> String {
        "\(task.displayTypeName) '\(task.displayBookTitle)' bị dừng giữa chừng vì app đã tắt. Thử lại ở mục Tải xuống."
    }
}

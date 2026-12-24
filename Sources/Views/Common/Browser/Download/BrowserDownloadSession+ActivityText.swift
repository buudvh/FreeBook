import Foundation

/// Chữ + tiến độ của một lượt tải từ trình duyệt, dùng chung cho mục "Đang chạy" của sheet hub và màn Thông báo.
extension BrowserDownloadSession.Item {
    /// "Trình duyệt · 12,4 MB / 27,5 MB · 45%"; máy chủ không báo dung lượng ⇒ "Trình duyệt · đã nhận 8,2 MB".
    var activityDetail: String {
        guard phase == .downloading else { return "Trình duyệt · đang nhập…" }
        let received = BrowserDownloadSession.sizeText(receivedBytes)
        guard let fraction, let totalBytes else { return "Trình duyệt · đã nhận \(received)" }
        return "Trình duyệt · \(received) / \(BrowserDownloadSession.sizeText(totalBytes)) · \(Int(fraction * 100))%"
    }

    /// `nil` ⇒ thanh chạy vô định.
    var activityFraction: Double? { phase == .downloading ? fraction : nil }
}

extension BrowserDownloadSession {
    nonisolated static func sizeText(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        // Mới nhận vài byte: "0 KB" thay vì chữ "Zero KB".
        formatter.allowsNonnumericFormatting = false
        return formatter.string(fromByteCount: bytes)
    }

    /// Các lượt đáng hiện thành dòng "đang chạy": bỏ lượt đang nhập khi Kệ đã có dòng "Nhập truyện" của chính nó.
    @MainActor
    var activityItems: [Item] {
        BookImportProgressCenter.shared.isRunning ? items.filter { $0.phase == .downloading } : items
    }
}

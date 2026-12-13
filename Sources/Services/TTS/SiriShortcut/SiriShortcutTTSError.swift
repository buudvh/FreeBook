import Foundation

/// Lỗi của trình đọc "Siri giọng hay (Phím tắt)". Kiểu riêng để `RemoteTTSAttemptPolicy.isRetryable` không thử lại các lỗi
/// chắc chắn lặp lại — phím tắt chưa chạy thì thử lại chỉ tốn thời gian, giọng dự phòng phải tiếp quản ngay (retry vẫn
/// chỉ ở **một** tầng: coordinator). Hết giờ chờ tiếng (phím tắt chậm) là `TTSSynthesisTimeoutError` — vẫn thử lại.
enum SiriShortcutTTSError: LocalizedError {
    /// Không có phím tắt nào đang hỏi việc (không long-poll nào đang chờ, không lượt nào vừa hỏi / gửi tiếng).
    case shortcutNotRunning
    /// Phím tắt gửi về thứ không phải file tiếng (thường do chọn sai kiểu thân "Tệp" trong hành động Lấy nội dung URL).
    case invalidAudio(bytes: Int)
    /// Không bật được máy chủ 127.0.0.1 (cổng đang bị chiếm…).
    case serverUnavailable

    var errorDescription: String? {
        switch self {
        case .shortcutNotRunning:
            return "Phím tắt chưa chạy — mở lại LiveContainer hoặc bấm \"Chạy phím tắt\" ở Cài đặt TTS"
        case .invalidAudio(let bytes):
            return "Phím tắt gửi về dữ liệu không phải âm thanh (\(bytes) byte) — kiểm tra bước gửi tiếng chọn thân \"Tệp\""
        case .serverUnavailable:
            return "Không bật được máy chủ 127.0.0.1 cho phím tắt — thử đổi cổng ở Cài đặt TTS"
        }
    }
}

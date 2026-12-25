import Foundation

/// Lỗi của công cụ tiện ích, chữ đưa thẳng cho AI và hiện ở dòng bước.
struct AISourceError: LocalizedError {
    let message: String
    var errorDescription: String? { message }

    init(_ message: String) {
        self.message = message
    }
}

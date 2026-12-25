import Foundation

/// Một lần chạy công cụ trả về gì, đã đọc khỏi `JSValue` và cắt theo giới hạn.
struct AIExtensionToolReply: Sendable {
    /// Truyện script đưa ra; app tự tìm tiện ích đã cài mở được link đó.
    struct Book: Sendable {
        let title: String
        let author: String
        let cover: String
        let link: String
    }

    var text = ""
    /// Chữ ngắn thêm vào dòng bước, vd tên trang đã tìm.
    var note = ""
    var output = AIExtensionToolOutput()
    var books: [Book] = []
    /// Tham số như của `propose_name` / `propose_vietphrase` / `propose_bookmark`, kèm `type`.
    var proposals: [AIJSONValue] = []

    var isEmpty: Bool {
        text.isEmpty && output.isEmpty && books.isEmpty && proposals.isEmpty
    }
}

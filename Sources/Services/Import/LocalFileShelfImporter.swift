import Foundation
import SwiftData

/// Nhập **một file trên máy** vào Kệ **không qua sheet xác nhận** — dùng cho file tải về từ trình duyệt: cùng đường
/// phân loại / bóc tách / ghi với nút nhập của Kệ, lấy mọi lựa chọn mặc định của sheet.
///
/// - Phân loại theo đuôi bằng `LocalMediaImportRoute` (như Kệ): chữ ⇒ `BookImportService.parse` (bảng mã tự dò, quy tắc
///   TOC đang bật, tách chương tự động) rồi `LocalTextBookCommitter`; ZIP/CBZ ⇒ `LocalMediaArchiveImporter` (có video ⇒
///   phim, không ⇒ truyện tranh) rồi `LocalMediaBookCommitter`; video ⇒ một phim. Tên = tên mặc định trên sheet
///   (`defaultTitle`, tên file bỏ đuôi; truyện chữ lấy tên đọc được trong file).
/// - Khác sheet của Kệ: không hỏi mật khẩu (`BookImportService.ImportError.passwordRequired` ném lên để người gọi cho
///   lưu file về máy rồi nhập ở Kệ), PDF lẫn trang scan (`ParsedBook.warningNote`) nhập luôn phần có chữ.
/// - File: truyện chữ bị xoá khi ghi xong (`LocalTextBookCommitter`), ZIP/video bị **chuyển** vào thư mục làm việc của
///   lượt nhập (`LocalMediaImportWorkspace.adopt`). Bóc tách lỗi thì file còn nguyên — người gọi tự dọn.
///
/// Người gọi phải tự lọc loại trước (`route` coi mọi đuôi lạ là chữ). Không toast (`SERVICE_TOAST_COUPLING`).
@MainActor
enum LocalFileShelfImporter {
    struct Outcome: Sendable {
        let bookId: String
        /// Tên hiện ở toast (truyện chữ: đã dịch theo nguồn "local").
        let title: String
    }

    enum ImportError: LocalizedError {
        case rejected(String)

        var errorDescription: String? {
            switch self {
            case .rejected(let message): return message
            }
        }
    }

    /// `context` phải là context của main — sách vừa tạo hiện ngay ở Kệ.
    static func importFile(at fileURL: URL, in context: ModelContext) async throws -> Outcome {
        guard let route = LocalMediaImportRoute.route(for: [fileURL]) else {
            throw ImportError.rejected("Không có file để nhập.")
        }
        switch route {
        case .text(let url):
            let fileName = url.lastPathComponent
            let result = try await Task.detached(priority: .userInitiated) {
                try await BookImportService.parse(BookImportService.Request(tempFileUrl: url, fileName: fileName))
            }.value
            let outcome = try await LocalTextBookCommitter.commit(
                parsed: result.parsed,
                fileName: fileName,
                tempFileUrl: url,
                in: context
            )
            return Outcome(bookId: outcome.bookId, title: outcome.displayTitle)
        case .archive(let url):
            let prepared = try await Task.detached(priority: .userInitiated) {
                try LocalMediaArchiveImporter.prepare(pickedURL: url)
            }.value
            switch prepared {
            case .comic(let plan):
                let outcome = try await LocalMediaBookCommitter.commitComic(plan, title: plan.defaultTitle, in: context)
                return Outcome(bookId: outcome.bookId, title: outcome.title)
            case .video(let plan):
                let outcome = try await LocalMediaBookCommitter.commitVideo(plan, title: plan.defaultTitle, in: context)
                return Outcome(bookId: outcome.bookId, title: outcome.title)
            }
        case .video(let urls):
            let plan = try await Task.detached(priority: .userInitiated) {
                try LocalVideoImporter.prepare(pickedURLs: urls)
            }.value
            let outcome = try await LocalMediaBookCommitter.commitVideo(plan, title: plan.defaultTitle, in: context)
            return Outcome(bookId: outcome.bookId, title: outcome.title)
        case .rejected(let message):
            throw ImportError.rejected(message)
        }
    }
}

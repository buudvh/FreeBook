import SwiftUI

/// Màn của một truyện đang nằm trong cây màn (1.3.1411): Chi tiết (`BookDetailView`, khoá theo cặp link chi tiết + tiện ích
/// — đúng cặp Chi tiết dùng để tìm `Book`) và màn đọc / xem / nghe mở qua router (`BookContentDestination`, khoá theo
/// `bookId`). Lượt chuyển truyện mất nguồn (`MissingSourceRebindRunner`) hỏi ở đây để **không ghi** `Book` khi màn của
/// chính truyện đó còn mở: các màn đó giữ `extensionPackageId` cũ từ lúc mở (và còn có thể ghi ngược lại khi lưu chương),
/// Chi tiết tìm truyện theo cặp (link, tiện ích cũ). Trước 1.3.1410 việc chuyển chỉ chạy từ danh sách nên không cần; nút
/// "Chuyển" ở sheet hub bấm được ở mọi màn.
///
/// Đăng ký bằng `.registersOpenBookScreen(_:)`: token nằm trong `@State` nên sống **đúng bằng** định danh của màn trong cây
/// view — kể cả lúc bị màn khác đẩy lên che (khác `onDisappear`, vốn chạy cả khi Chi tiết mở Reader bên trên) — màn bị gỡ
/// ⇒ `deinit` bỏ đăng ký. Đếm theo khoá nên hai màn cùng khoá không xoá nhầm của nhau. Khoá `NSLock` vì `deinit` không
/// chạy trên main.
enum OpenBookScreenRegistry {
    final class Token {
        private let key: String

        init(key: String) {
            self.key = key
            OpenBookScreenRegistry.add(key)
        }

        deinit { OpenBookScreenRegistry.remove(key) }
    }

    /// Gắn token vào định danh của màn (tạo ở lần hiện đầu, không tạo lại khi màn hiện lại).
    struct Registration: ViewModifier {
        let key: String
        @State private var token: Token?

        func body(content: Content) -> some View {
            content.onAppear {
                if token == nil { token = Token(key: key) }
            }
        }
    }

    private static let lock = NSLock()
    private nonisolated(unsafe) static var counts: [String: Int] = [:]

    static func bookKey(_ bookId: String) -> String { "book|\(bookId)" }

    static func detailKey(detailUrl: String, packageId: String) -> String { "detail|\(packageId)|\(detailUrl)" }

    /// Màn đọc / xem / nghe của `bookId`, hoặc Chi tiết của cặp (link, tiện ích) đang mở.
    static func isOpen(bookId: String, detailUrl: String?, packageId: String?) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if counts[bookKey(bookId), default: 0] > 0 { return true }
        guard let detailUrl, let packageId else { return false }
        return counts[detailKey(detailUrl: detailUrl, packageId: packageId), default: 0] > 0
    }

    private static func add(_ key: String) {
        lock.lock()
        defer { lock.unlock() }
        counts[key, default: 0] += 1
    }

    private static func remove(_ key: String) {
        lock.lock()
        defer { lock.unlock() }
        let next = counts[key, default: 0] - 1
        counts[key] = next > 0 ? next : nil
    }
}

extension View {
    /// Ghi nhận màn của một truyện đang mở — xem `OpenBookScreenRegistry`.
    func registersOpenBookScreen(_ key: String) -> some View {
        modifier(OpenBookScreenRegistry.Registration(key: key))
    }
}

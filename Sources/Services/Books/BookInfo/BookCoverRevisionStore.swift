import Foundation
import Observation

/// Mốc "bìa của truyện này vừa được người dùng đổi". `BookCoverView` đọc `revision(for:)` trong khoá `.task` ⇒ mọi bìa đang hiện
/// của truyện đó (Kệ, Chi tiết, popup) nạp lại ngay, không phải mở lại màn. Chỉ sống trong RAM.
@MainActor
@Observable
final class BookCoverRevisionStore {
    static let shared = BookCoverRevisionStore()

    private var revisions: [String: Int] = [:]

    private init() {}

    func revision(for bookId: String) -> Int {
        revisions[bookId] ?? 0
    }

    func bump(bookId: String) {
        revisions[bookId, default: 0] += 1
    }
}

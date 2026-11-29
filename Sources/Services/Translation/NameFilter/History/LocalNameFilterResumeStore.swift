import Foundation

/// **Điểm tiếp nối** của Lọc name local theo truyện (2026-11-29, anh Bửu: "làm thêm option chương trước kia lọc như AI",
/// "thêm vp/name xong thì trở về lọc name local và chọn chương tiếp theo"): chỉ số chương (0-based theo mục lục) cuối cùng
/// đã đọc ở lượt lọc gần nhất **có kết thúc** — ra màn duyệt, hoặc lọc xong mà không ra name, kể cả bấm "Dừng" (tính tới
/// chương đã đọc tới). Lượt lỗi / bị huỷ (đóng màn giữa chừng) không ghi. Lượt mới ghi đè, không lấy max — như điểm tiếp
/// nối của quét tên AI (`AINameScanScopeStore`), nhưng hai bên **riêng**, không dùng chung.
///
/// Hàng "Tiếp nối lần lọc trước" ở Phạm vi lọc (`LocalNameFilterSheet+Scope`) bắt đầu từ chương đã tải đầu tiên sau điểm
/// này; ghi ở `LocalNameFilterSession.endHistory`.
///
/// `UserDefaults` = từ điển `bookId → Int`, khoá chữ thường không dấu chấm ⇒ `BackupSettingsArchiver` tự gói. Đổi nguồn
/// chép (truyện đích đã có thì giữ — chương đã tải được chép theo đúng vị trí nên chỉ số vẫn đúng), xoá truyện thì xoá.
final class LocalNameFilterResumeStore: @unchecked Sendable {
    static let shared = LocalNameFilterResumeStore()

    static let userDefaultsKey = "localNameFilterResumeByBook"

    /// Đọc-sửa-ghi một từ điển chung cho mọi truyện ⇒ tuần tự hoá (đổi nguồn chạy ngoài main).
    private let lock = NSLock()

    private init() {}

    /// `nil` = truyện chưa có lượt lọc nào kết thúc.
    func chapterIndex(bookId: String) -> Int? {
        guard !bookId.isEmpty else { return nil }
        return UserDefaults.standard.dictionary(forKey: Self.userDefaultsKey)?[bookId] as? Int
    }

    func setChapterIndex(_ index: Int, bookId: String) {
        guard !bookId.isEmpty else { return }
        update { $0[bookId] = index }
    }

    /// Chép điểm của truyện cũ sang truyện đích nếu đích chưa có. Không xoá gì.
    func copy(from oldBookId: String, to newBookId: String) {
        guard !oldBookId.isEmpty, !newBookId.isEmpty, oldBookId != newBookId else { return }
        update { table in
            guard table[newBookId] == nil, let value = table[oldBookId] as? Int else { return }
            table[newBookId] = value
        }
    }

    func remove(bookId: String) {
        guard !bookId.isEmpty else { return }
        update { $0[bookId] = nil }
    }

    private func update(_ change: (inout [String: Any]) -> Void) {
        lock.lock()
        defer { lock.unlock() }
        var table = UserDefaults.standard.dictionary(forKey: Self.userDefaultsKey) ?? [:]
        let before = table.count
        change(&table)
        if table.isEmpty {
            if before > 0 { UserDefaults.standard.removeObject(forKey: Self.userDefaultsKey) }
            return
        }
        UserDefaults.standard.set(table, forKey: Self.userDefaultsKey)
    }
}

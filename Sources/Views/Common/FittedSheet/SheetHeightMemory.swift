import CoreGraphics
import Foundation

/// **Bộ nhớ chiều cao chung của mọi sheet cao vừa nội dung** (1.3.1191, anh Bửu: "tất cả các sheet đều bị chung một lỗi lần
/// đầu mở sheet đầu giật một cái do điều chỉnh chiều cao") — lưu qua các lần mở app (`UserDefaults` `sheetFittedHeights`,
/// khoá = tên sheet).
///
/// Vì sao: mọi kiểu sheet tự khớp chiều cao của app (đo bằng `GeometryReader` — sheet hub, đĩa nghe nhạc / truyện, sheet
/// "+" kiểu hub, panel bôi đen của Reader / truyện tranh, "đang đọc chương này"; đo bằng đầu dò UIKit — `fittedScrollSheet`;
/// màn Sửa từ — `DictEntryEditSheet.FittedDetent`) trước đây mở ở nấc **tạm** (`.medium`, `fallback`, 420) hoặc chiều cao chỉ
/// nhớ trong phiên app, rồi đo xong mới nhảy sang nấc thật ⇒ lần mở đầu (mỗi lần mở app) luôn giật. Log máy 1.3.1188 xác
/// nhận với màn Thêm hậu tố: `420 ⇒ 539` ngay sau khi mở. Nay sheet mở luôn ở chiều cao đã nhớ của chính nó; chỉ đổi khi nội
/// dung lần này thật sự khác (cao / thấp hơn lần trước), và chỉ lần mở **đầu tiên trên máy** của mỗi sheet mới phải đo từ nấc
/// tạm.
///
/// Không gắn actor (bộ đo của màn Sửa từ là struct không cô lập) ⇒ khoá. Số ngoài `validRange` (dữ liệu hỏng, máy khác qua
/// sao lưu) bị bỏ; chỉ ghi `UserDefaults` khi chiều cao thật sự đổi.
enum SheetHeightMemory {
    private static let defaultsKey = "sheetFittedHeights"
    private static let validRange: ClosedRange<CGFloat> = 80...1400
    private static let lock = NSLock()
    private static var heights: [String: CGFloat] = load()

    /// Chiều cao đã nhớ của sheet `key`; `nil` = chưa từng đo trên máy này.
    static func height(for key: String) -> CGFloat? {
        lock.lock()
        defer { lock.unlock() }
        return heights[key]
    }

    /// Ghi chiều cao vừa đo / vừa khớp của sheet `key`.
    static func remember(_ height: CGFloat, for key: String) {
        guard validRange.contains(height) else { return }
        lock.lock()
        defer { lock.unlock() }
        guard abs((heights[key] ?? 0) - height) > 0.5 else { return }
        heights[key] = height
        UserDefaults.standard.set(heights.mapValues { Double($0) }, forKey: defaultsKey)
    }

    private static func load() -> [String: CGFloat] {
        guard let raw = UserDefaults.standard.dictionary(forKey: defaultsKey) as? [String: Double] else { return [:] }
        return raw.reduce(into: [:]) { result, item in
            let value = CGFloat(item.value)
            if validRange.contains(value) { result[item.key] = value }
        }
    }
}

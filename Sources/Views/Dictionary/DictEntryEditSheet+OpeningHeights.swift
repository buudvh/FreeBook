import SwiftUI

/// **Nấc lúc mở** của màn Sửa từ vừa khít, theo kiểu màn (`FittedDetent.cacheKey`) — **nhớ qua các lần mở app** (1.3.1189,
/// `UserDefaults` `dictEntryEditOpeningHeights`; trước đó chỉ nhớ trong phiên app).
///
/// Vì sao (log máy của anh Bửu 2026-12-01, màn Thêm hậu tố / tiền tố "nháy như tải lại sau vài giây"): màn **không** bị dựng
/// lại (một dòng `⌨️ … mở sheet` mỗi lần, không có "hiện lại") mà trượt lên ở nấc **đoán** rồi ~0,6 s sau, lúc trình bày
/// xong, mới khớp nội dung: `420 ⇒ 539` lần đầu mỗi phiên app (420 = `initialHeight`), `539 ⇒ 520` / `544 ⇒ 539` khi xen
/// kẽ Thêm từ name và Sửa (hai màn từng chung khoá nên đè nấc của nhau). Cú co / giãn sau khi mở là "nháy". Nay khoá tách
/// Thêm từ name khỏi Sửa (`FittedDetent.init`) và số nhớ còn qua lần mở app sau ⇒ chỉ lần mở **đầu tiên** của mỗi kiểu màn
/// trên máy mới phải co / giãn.
///
/// Chỉ đọc / ghi trên main (view của sheet).
extension DictEntryEditSheet.FittedDetent {
    static var openingHeights: [String: CGFloat] = loadOpeningHeights()
    private static let openingHeightsKey = "dictEntryEditOpeningHeights"
    /// Số nhớ ngoài khoảng này (dữ liệu hỏng, máy khác qua sao lưu) ⇒ bỏ.
    private static let storedHeightRange: ClosedRange<CGFloat> = 200...1200

    private static func loadOpeningHeights() -> [String: CGFloat] {
        guard let raw = UserDefaults.standard.dictionary(forKey: openingHeightsKey) as? [String: Double] else {
            return [:]
        }
        return raw.reduce(into: [:]) { result, item in
            let value = CGFloat(item.value)
            if storedHeightRange.contains(value) { result[item.key] = value }
        }
    }

    /// Ghi nấc vừa khít mới của kiểu màn `key`; chỉ ghi `UserDefaults` khi thật sự đổi.
    static func rememberOpeningHeight(_ height: CGFloat, for key: String) {
        guard storedHeightRange.contains(height), abs((openingHeights[key] ?? 0) - height) > 0.5 else { return }
        openingHeights[key] = height
        UserDefaults.standard.set(openingHeights.mapValues { Double($0) }, forKey: openingHeightsKey)
    }
}

import Foundation

/// Cách đọc Hán Việt của **một** chữ trong từ điển Phiên âm (`TranslationManager.phienAmMap`) — 1.3.1146.
///
/// Từ điển Phiên âm của người dùng có thể ghi nhiều cách đọc cho một chữ (`行=hành/hàng`). Ghép nguyên giá trị làm bản
/// dịch ra "hành/hàng" ở mọi chỗ dịch bằng phiên âm — chữ lạ không có trong VietPhrase / Name, tên tác giả, token rule
/// `<hv>` / `<hn>` — và chip Hán Việt bị cắt ở dấu "/" (anh Bửu, 1.3.1145 – 1.3.1146). Mọi chỗ cần **một** cách đọc của
/// một chữ đi qua đây ⇒ lấy cách đọc **đầu**. (Lọc name local có bản riêng `LocalNameFilterRules.firstReading`.)
enum PhienAmReading {
    /// Chữ có trong bảng ⇒ cách đọc đầu: tách `/` `|` `;`, bỏ phần rỗng ("/hàng" ⇒ "hàng"). Giá trị không có dấu ngăn thì
    /// trả **nguyên văn** như trước 1.3.1146; toàn phần rỗng hoặc chữ không có trong bảng ⇒ chính chữ đó.
    static func reading(of character: String, in map: [String: String]) -> String {
        guard let value = map[character] else { return character }
        guard value.contains(where: isSeparator) else { return value }
        for piece in value.split(whereSeparator: isSeparator) {
            let trimmed = piece.trimmingCharacters(in: .whitespaces)
            if !trimmed.isEmpty { return trimmed }
        }
        return character
    }

    private static func isSeparator(_ character: Character) -> Bool {
        character == "/" || character == "|" || character == ";"
    }
}

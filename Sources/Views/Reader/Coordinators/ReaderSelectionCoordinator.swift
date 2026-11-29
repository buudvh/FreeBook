import Foundation

@MainActor
public final class ReaderSelectionCoordinator {
    public static let shared = ReaderSelectionCoordinator()

    private init() {}

    public func getHanViet(for word: String) -> String {
        Self.hanViet(for: word)
    }

    /// Hán Việt của cả từ = cách đọc của **từng chữ** ghép bằng dấu cách. Chữ có nhiều cách đọc trong từ điển Phiên âm
    /// ("行=hành/hàng") ⇒ lấy cách đọc **đầu** (1.3.1145, anh Bửu: trước đây giữ nguyên "hành/hàng" nên chip Hán Việt của
    /// 行走 thành "hành/hàng tẩu" rồi bị bộ dựng chip cắt ở dấu "/" thành hai chip sai "hành" và "hàng tẩu"). Cách đọc rỗng
    /// ("行=/hàng") ⇒ phần không rỗng đầu tiên (`PhienAmReading`, dùng chung với đường dịch từ 1.3.1146); không có gì ⇒ giữ chữ Hán.
    nonisolated static func hanViet(for word: String) -> String {
        let phienAm = TranslationManager.shared.phienAmMap
        var list: [String] = []
        for char in word {
            let key = String(char)
            list.append(PhienAmReading.reading(of: key, in: phienAm))
        }
        return list.joined(separator: " ")
    }

    /// Luật nằm ở `TextCaseFormatter` (dùng chung với thanh công cụ trên bàn phím); giữ hàm này để panel Dịch
    /// không phải đổi chỗ gọi.
    public func formatMeaning(_ input: String, style: String) -> String {
        TextCaseFormatter.format(input, style: style)
    }
}

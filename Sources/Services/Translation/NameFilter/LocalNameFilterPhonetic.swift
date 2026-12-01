import Foundation

/// **Phiên âm Nhật / Anh** cho hai nút "Nhật" | "Anh" ở màn Sửa từ (1.3.1181, anh Bửu: "Thêm 2 dịch sang phiên âm nhật/anh
/// trong sửa từ"; mockup duyệt 2026-12-01 — hai nút cuối hàng aa…AA, bấm ⇒ điền ô nghĩa bằng phiên âm của phần chữ đang
/// chọn). Dùng lại hai bộ của Lọc name local, không thêm dữ liệu:
/// - **Nhật**: bảng tên Nhật (`LocalNameFilterJapaneseNames`) — kính ngữ ở cuối ⇒ "Romaji-kun" (như đường tên Nhật của bộ
///   lọc), cả cụm là tên / họ trong bảng hoặc ghép được họ + tên (`compose`, nhận cả 1 chữ) ⇒ romaji đó, không thì đoán từng chữ
///   (`guess`). Đọc bảng lần đầu (~0,9 MB) ⇒ gọi ngoài main.
/// - **Anh**: mô hình đoán tên Latin (`LocalNameFilterLatinModelGate`, ~155 KB, chưa có thì tự tải như khi bật "Ưu tiên tên
///   Latin") — 班森 ⇒ Benson.
/// Cụm có dấu ngăn tên (`·` `.` `•`) hay dấu cách ⇒ phiên từng mảnh rồi nối bằng dấu cách. Mảnh nào không phiên được ⇒ `nil`
/// (nơi gọi báo, ô nghĩa giữ nguyên).
enum LocalNameFilterPhonetic {
    typealias Word = LocalNameFilterWord

    /// Romaji của `text`; `nil` = thiếu bảng hoặc có mảnh không phiên được.
    static func japanese(_ text: String) -> String? {
        guard let table = LocalNameFilterJapaneseNames.shared else { return nil }
        let pieces = pieces(of: text)
        guard !pieces.isEmpty else { return nil }
        var parts: [String] = []
        for piece in pieces {
            guard let romaji = japanese(piece, table: table) else { return nil }
            parts.append(romaji)
        }
        return parts.joined(separator: " ")
    }

    private static func japanese(_ word: Word, table: LocalNameFilterJapaneseNames) -> String? {
        if let honorific = table.honorific(of: word), let core = japaneseCore(honorific.core, table: table) {
            return core + "-" + honorific.romaji
        }
        return japaneseCore(word, table: table)
    }

    private static func japaneseCore(_ word: Word, table: LocalNameFilterJapaneseNames) -> String? {
        table.compose(word, allowsSingle: true)?.text ?? table.guess(word)
    }

    /// Tên Latin đoán cho `text`; `nil` = có mảnh không đoán được. Ném lỗi nạp / tải mô hình.
    static func english(_ text: String) async throws -> String? {
        let pieces = pieces(of: text)
        guard !pieces.isEmpty else { return nil }
        let model = try await LocalNameFilterLatinModelGate.shared.model()
        var parts: [String] = []
        for piece in pieces {
            guard let guess = model.predict(piece.scalars) else { return nil }
            parts.append(guess)
        }
        return parts.joined(separator: " ")
    }

    /// Các mảnh không rỗng, tách theo dấu ngăn tên và khoảng trắng (cả khoảng trắng toàn khổ).
    private static func pieces(of text: String) -> [Word] {
        let word = Word(text.trimmingCharacters(in: .whitespacesAndNewlines))
        let breaks = LocalNameFilterProperNames.separators.union([0x20, 0x3000])
        return word.scalars.split { breaks.contains($0) }.map { Word(scalars: Array($0)) }
    }
}

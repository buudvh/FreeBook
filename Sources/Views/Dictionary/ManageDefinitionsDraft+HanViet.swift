import Foundation

/// Nhóm **HV** của màn Quản lý nghĩa từ (1.3.1254, anh Bửu: "thêm quản lý hán việt vào cả quản lý nghĩa từ", chọn phương án
/// B của mockup https://claude.ai/artifact/AcJyeGSG7nTYPXqZgnQWtA — gộp chung một thẻ, sau nhóm Pronoun).
///
/// Mỗi chữ Hán khác nhau của từ là một nhóm; chip = các cách đọc của chữ đó trong từ điển Phiên âm (`ChinesePhienAmWords.txt`,
/// chỉ có bản chung). Chip **đầu** là cách đọc dùng khi ghép Hán Việt (`PhienAmReading`, 1.3.1145 – 1.3.1146) ⇒ đổi chỗ chip
/// là đổi cách đọc chính. Đóng màn ⇒ các chữ đã đổi ghi **một lượt** vào file Phiên âm gốc
/// (`GlobalDictionaryEditor.applyBaseChanges`).
extension ManageDefinitionsDraft {
    private static let hanVietPrefix = "HV|"

    static func hanVietSource(for character: String) -> String {
        hanVietPrefix + character
    }

    static func isHanVietSource(_ source: String) -> Bool {
        source.hasPrefix(hanVietPrefix)
    }

    /// Chữ Hán của nhóm HV; nguồn khác ⇒ `nil`.
    static func hanVietCharacter(of source: String) -> String? {
        guard isHanVietSource(source) else { return nil }
        return String(source.dropFirst(hanVietPrefix.count))
    }

    /// Mọi nhóm sửa được của bản nháp: năm nhóm nghĩa rồi các nhóm HV.
    var allSources: [String] {
        Self.editableSources + hanVietSources
    }

    /// Tách giá trị Phiên âm thành từng cách đọc — cùng bộ dấu ngăn với `PhienAmReading` (`/` `|` `;`, thêm `¦` như nghĩa).
    /// Phần rỗng bỏ hẳn (khác nghĩa VP): cách đọc rỗng không bao giờ được dùng (`PhienAmReading` bỏ qua), nên giữ lại chỉ
    /// sinh chip "Nghĩa…" vô nghĩa. Bản nháp và phép so "đã sửa chưa" lúc lưu cùng dựng qua đây ⇒ chữ không đụng tới không
    /// bị ghi lại.
    static func splitReadings(_ value: String) -> [String] {
        value.split { $0 == "/" || $0 == "|" || $0 == ";" || $0 == "¦" }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// Dòng Hán Việt của cả từ theo bản nháp — cùng luật `ReaderSelectionCoordinator.hanViet(for:)`: mỗi chữ lấy cách đọc
    /// **đầu**, chữ chưa có cách đọc nào giữ nguyên chữ gốc, ghép bằng dấu cách. Chưa hạ chữ thường.
    var hanVietReading: String {
        hanVietPieces.map { piece in
            switch piece {
            case .fixed(let reading):
                return reading
            case .source(let source):
                return activeMeanings(for: source).first ?? Self.hanVietCharacter(of: source) ?? ""
            }
        }
        .joined(separator: " ")
    }

    /// Các chữ có nhóm HV khác `initial`: giá trị mới nối bằng `/`, hết cách đọc ⇒ `nil` (xoá mục khỏi Phiên âm).
    func hanVietChanges(from initial: ManageDefinitionsDraft) -> [(key: String, value: String?)] {
        hanVietSources.compactMap { source in
            let readings = activeMeanings(for: source)
            guard readings != initial.activeMeanings(for: source),
                  let character = Self.hanVietCharacter(of: source) else { return nil }
            return (key: character, value: readings.isEmpty ? nil : readings.joined(separator: "/"))
        }
    }
}

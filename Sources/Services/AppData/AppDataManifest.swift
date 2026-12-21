import Foundation

/// Nguồn duy nhất quản lý URL/revision/SHA/dung lượng dữ liệu **trong app**
/// (anh Bửu 2026-12-21): file `data-urls.json` đóng trong bundle. Thêm dữ liệu
/// mới thì thêm vào file json đó, không thêm URL/revision/SHA trực tiếp trong
/// code. Ext cài ngoài không nằm trong file này.
enum AppDataManifest {
    private static let root: [String: Any] = {
        guard let url = Bundle.main.url(forResource: "data-urls", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data),
              let dict = object as? [String: Any] else {
            assertionFailure("Thiếu hoặc hỏng data-urls.json trong bundle")
            return [:]
        }
        return dict
    }()

    /// Chuỗi tại đường dẫn khoá, ví dụ `["tts", "donglao", "revision"]`.
    static func string(_ path: [String]) -> String? {
        var current: Any = root
        for key in path {
            guard let dict = current as? [String: Any], let next = dict[key] else { return nil }
            current = next
        }
        return current as? String
    }

    static func revision(_ path: [String]) -> String {
        string(path + ["revision"]) ?? "main"
    }

    static var repositoryId: String {
        string(["repository", "id"]) ?? ""
    }

    static func url(_ path: [String]) -> URL? {
        string(path).flatMap(URL.init(string:))
    }
}

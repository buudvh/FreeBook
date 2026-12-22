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

    /// Mục file trong mảng `files` của một nhóm dữ liệu, tra theo đuôi đường dẫn
    /// (ví dụ nhóm `["tts", "vipocket"]`, file `vipocket_tts_v2_fp16.onnx`).
    static func file(_ path: [String], named name: String) -> [String: Any]? {
        var current: Any = root
        for key in path {
            guard let dict = current as? [String: Any], let next = dict[key] else { return nil }
            current = next
        }
        let files = (current as? [String: Any])?["files"] as? [[String: Any]] ?? []
        return files.first { ($0["path"] as? String)?.hasSuffix("/" + name) == true }
    }

    static func fileString(_ path: [String], named name: String, key: String) -> String? {
        file(path, named: name)?[key] as? String
    }

    static func fileInt64(_ path: [String], named name: String, key: String) -> Int64? {
        (file(path, named: name)?[key] as? NSNumber)?.int64Value
    }
}

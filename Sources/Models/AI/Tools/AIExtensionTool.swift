import Foundation

/// Một công cụ do tiện ích loại `tool` khai trong `tools` của `plugin.json`.
public struct AIExtensionTool: Sendable, Equatable, Identifiable {
    /// Tiền tố tên hàm gửi cho AI, để không bao giờ trùng công cụ có sẵn của app.
    static let functionPrefix = "ext_"
    static let defaultTimeout = 30
    static let maxTimeout = 60

    public let packageId: String
    public let extensionName: String
    public let name: String
    public let title: String
    public let description: String
    public let script: String
    public let inputs: [AIExtensionToolInput]
    /// Công cụ gửi / thay đổi thứ gì đó ngoài app ⇒ hỏi người đọc trước **mỗi** lần chạy, ở mọi chế độ.
    public let sends: Bool
    public let timeout: Int

    public var id: String { functionName }

    /// Tên hàm AI thấy: `ext_<6 ký tự theo tiện ích>_<name>`, luôn hợp `^[a-zA-Z0-9_-]{1,64}$`.
    public var functionName: String {
        Self.functionPrefix + String(packageId.sha256().prefix(6)) + "_" + name
    }

    init?(dictionary: [String: Any], packageId: String, extensionName: String) {
        guard let name = dictionary["name"] as? String,
              name.range(of: "^[A-Za-z][A-Za-z0-9_-]{0,39}$", options: .regularExpression) != nil,
              let script = dictionary["script"] as? String, !script.isEmpty,
              let description = dictionary["description"] as? String, !description.isEmpty else { return nil }
        let rawInputs = dictionary["input"] as? [String: Any] ?? [:]
        let inputs = rawInputs.compactMap { key, value in
            (value as? [String: Any]).flatMap { AIExtensionToolInput(key: key, dictionary: $0) }
        }
        guard inputs.count == rawInputs.count else { return nil }
        self.packageId = packageId
        self.extensionName = extensionName
        self.name = name
        self.script = script
        self.description = String(description.prefix(500))
        // `JSONSerialization` không giữ thứ tự khoá: ô bắt buộc trước, rồi theo tên.
        self.inputs = inputs.sorted { ($0.isRequired ? 0 : 1, $0.key) < ($1.isRequired ? 0 : 1, $1.key) }
        title = (dictionary["title"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? name
        sends = dictionary["sends"] as? Bool ?? false
        timeout = min(max(dictionary["timeout"] as? Int ?? Self.defaultTimeout, 5), Self.maxTimeout)
    }
}

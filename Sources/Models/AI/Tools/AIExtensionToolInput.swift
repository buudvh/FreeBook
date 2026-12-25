import Foundation

/// Một ô đầu vào của công cụ (`input` trong `plugin.json`).
public struct AIExtensionToolInput: Sendable, Equatable, Identifiable {
    public enum Kind: String, Sendable {
        case string
        case number
        case boolean
        case choice
        case list
        /// `id` của một kết quả đã tìm được; app đổi sang link thật trước khi đưa cho script.
        case result
    }

    public let key: String
    public let kind: Kind
    public let description: String
    public let isRequired: Bool
    /// Lựa chọn của `choice`.
    public let values: [String]

    public var id: String { key }

    init?(key: String, dictionary: [String: Any]) {
        guard key.range(of: "^[A-Za-z_][A-Za-z0-9_]{0,39}$", options: .regularExpression) != nil,
              let kind = Kind(rawValue: (dictionary["type"] as? String ?? "string").lowercased()) else { return nil }
        let values = (dictionary["values"] as? [Any])?.map { ($0 as? String) ?? "\($0)" } ?? []
        guard kind != .choice || !values.isEmpty else { return nil }
        self.key = key
        self.kind = kind
        self.values = values
        description = dictionary["description"] as? String ?? ""
        isRequired = dictionary["required"] as? Bool ?? false
    }
}

import Foundation

/// Lựa chọn của người dùng cho một tiện ích công cụ. Trường `nil` / thiếu = chưa chọn, theo mặc định.
public struct AIExtensionToolPreferences: Codable, Sendable, Equatable {
    /// `nil` = tự bật khi còn chỗ (`AIExtensionToolCatalog.maxActiveTools`).
    public var isOn: Bool?
    public var disabledTools: Set<String> = []
    public var needs: [String: Bool] = [:]

    public init() {}

    func allows(_ need: AIExtensionToolNeed, in manifest: AIExtensionToolManifest) -> Bool {
        manifest.needs.contains(need) && (needs[need.rawValue] ?? need.isOnByDefault(usesNetwork: manifest.usesNetwork))
    }

    func granted(in manifest: AIExtensionToolManifest) -> Set<AIExtensionToolNeed> {
        Set(manifest.needs.filter { allows($0, in: manifest) })
    }
}

import Foundation

/// Phần công cụ của `plugin.json` một tiện ích loại `tool`: xin dùng gì (`needs`) và có những công cụ nào (`tools`).
public struct AIExtensionToolManifest: Sendable, Equatable {
    static let maxTools = 4

    public let needs: [AIExtensionToolNeed]
    public let tools: [AIExtensionTool]

    public var usesNetwork: Bool { needs.contains(.network) }

    /// `nil` = tiện ích không phải loại `tool` hoặc không khai công cụ nào hợp lệ.
    static func load(_ ext: Extension) -> AIExtensionToolManifest? {
        guard isToolExtension(ext), !ext.localPath.isEmpty,
              let json = ExtensionPackageReader.manifest(localPath: ext.localPath),
              let rawTools = json["tools"] as? [[String: Any]] else { return nil }
        var names = Set<String>()
        let tools = rawTools.compactMap {
            AIExtensionTool(dictionary: $0, packageId: ext.packageId, extensionName: ext.name)
        }.filter { names.insert($0.name).inserted }.prefix(maxTools)
        guard !tools.isEmpty else { return nil }
        let declared = Set((json["needs"] as? [String] ?? []).compactMap(AIExtensionToolNeed.init(rawValue:)))
        return AIExtensionToolManifest(needs: AIExtensionToolNeed.allCases.filter(declared.contains), tools: Array(tools))
    }

    static func isToolExtension(_ ext: Extension) -> Bool {
        ExtensionFilterGroups.typeGroup(for: ext.type) == ExtensionFilterGroups.toolGroup
    }
}

import Foundation

/// Tiện ích công cụ đã cài và những công cụ đang đưa cho AI.
enum AIExtensionToolCatalog {
    /// Mỗi công cụ tốn token ở **mọi** lần gọi AI, nhiều quá AI còn chọn nhầm.
    static let maxActiveTools = 10

    struct Entry: Sendable, Identifiable {
        let ext: Extension
        let manifest: AIExtensionToolManifest
        let preferences: AIExtensionToolPreferences
        /// Rỗng khi tiện ích đang tắt, hoặc chưa ai bật mà đã hết chỗ.
        fileprivate(set) var activeTools: [AIExtensionTool] = []

        var id: String { ext.packageId }
        var isOn: Bool { !activeTools.isEmpty }

        fileprivate var wantedTools: [AIExtensionTool] {
            manifest.tools.filter { !preferences.disabledTools.contains($0.name) }
        }
    }

    /// Tiện ích người đọc tự bật được chỗ trước, rồi tới tiện ích mới cài (theo lúc cài) khi còn đủ chỗ cho cả tiện ích.
    static func entries() -> [Entry] {
        let store = AIExtensionToolStore.shared
        var list = ExtensionLibraryRepository.installedSnapshot().compactMap { ext -> Entry? in
            AIExtensionToolManifest.load(ext).map {
                Entry(ext: ext, manifest: $0, preferences: store.preferences(packageId: ext.packageId))
            }
        }.sorted { ($0.ext.installedAt ?? .distantPast, $0.id) < ($1.ext.installedAt ?? .distantPast, $1.id) }

        var remaining = maxActiveTools
        let chosen = list.indices.filter { list[$0].preferences.isOn == true }
        let automatic = list.indices.filter { list[$0].preferences.isOn == nil }
        for index in chosen + automatic {
            let wanted = list[index].wantedTools
            guard wanted.count <= remaining else { continue }
            list[index].activeTools = wanted
            remaining -= wanted.count
        }
        return list
    }

    /// Công cụ cho một câu hỏi: tiện ích NSFW chỉ khi người đọc gọi đúng tên.
    static func activeTools(for session: AISourceSession) -> [AIExtensionTool] {
        entries().filter {
            $0.isOn && AISourceCatalog.isAllowed($0.ext, session: session, currentPackageId: nil)
        }.flatMap(\.activeTools)
    }

    /// Bật / tắt cả tiện ích. `false` = hết chỗ, không đổi gì.
    @discardableResult
    static func setOn(_ isOn: Bool, packageId: String) -> Bool {
        change(packageId: packageId, needsRoom: isOn) { preferences, _ in
            preferences.isOn = isOn
        }
    }

    @discardableResult
    static func setTool(_ name: String, isOn: Bool, packageId: String) -> Bool {
        change(packageId: packageId, needsRoom: isOn) { preferences, entry in
            // Tiện ích đang tắt mà bật một công cụ ⇒ chỉ bật đúng công cụ đó.
            if isOn, !entry.isOn {
                preferences.isOn = true
                preferences.disabledTools = Set(entry.manifest.tools.map(\.name))
            }
            if isOn { preferences.disabledTools.remove(name) } else { preferences.disabledTools.insert(name) }
        }
    }

    private static func change(
        packageId: String, needsRoom: Bool, _ edit: (inout AIExtensionToolPreferences, Entry) -> Void
    ) -> Bool {
        let list = entries()
        guard let entry = list.first(where: { $0.id == packageId }) else { return false }
        var preferences = entry.preferences
        edit(&preferences, entry)
        // Tắt hết từng công cụ rồi bật lại cả tiện ích ⇒ bật lại mọi công cụ.
        if preferences.isOn == true, preferences.disabledTools.count >= entry.manifest.tools.count {
            preferences.disabledTools = []
        }
        if needsRoom {
            let others = list.filter { $0.id != packageId }.reduce(0) { $0 + $1.activeTools.count }
            guard others + entry.manifest.tools.count - preferences.disabledTools.count <= maxActiveTools else { return false }
            preferences.isOn = true
        }
        AIExtensionToolStore.shared.update(packageId: packageId) { $0 = preferences }
        return true
    }

    /// Ước tính thô: JSON khai báo, khoảng 3 ký tự một token với chữ Việt lẫn tiếng Anh.
    static func estimatedTokens(_ tools: [AIExtensionTool]) -> Int {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .withoutEscapingSlashes
        let characters = tools.reduce(0) { total, tool in
            let text = (try? encoder.encode(tool.definition)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
            return total + text.count
        }
        return (characters / 3 + 5) / 10 * 10
    }
}

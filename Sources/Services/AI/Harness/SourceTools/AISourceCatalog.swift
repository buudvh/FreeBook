import Foundation

/// Chọn tiện ích cho AI: chỉ bản đã cài và chạy được, đúng loại, bỏ tiện ích NSFW người đọc không gọi tên.
enum AISourceCatalog {
    /// Các loại AI dùng được (không có TTS, AI, công cụ).
    static let groups = [
        ExtensionFilterGroups.novelGroup, ExtensionFilterGroups.comicGroup, ExtensionFilterGroups.videoGroup,
        ExtensionFilterGroups.audioGroup, ExtensionFilterGroups.forumGroup, ExtensionFilterGroups.newsGroup,
        ExtensionFilterGroups.nameGroup, translateGroup
    ]
    static let translateGroup = "translate"

    static func group(of ext: Extension) -> String {
        guard LegadoSourcePolicy.isLegado(ext) else { return ExtensionFilterGroups.typeGroup(for: ext.type) }
        switch ExtensionContentKind(typeString: ext.type) {
        case .comic: return ExtensionFilterGroups.comicGroup
        case .audio: return ExtensionFilterGroups.audioGroup
        case .video: return ExtensionFilterGroups.videoGroup
        default: return ExtensionFilterGroups.novelGroup
        }
    }

    /// Mọi tiện ích dùng được của nhóm (`nil` = mọi nhóm), theo thứ tự quen dùng của người đọc.
    static func available(group: String?, session: AISourceSession, currentPackageId: String?) -> [Extension] {
        ExtensionSortPolicy.sorted(ExtensionLibraryRepository.installedSnapshot()).filter { ext in
            let own = self.group(of: ext)
            guard !ext.localPath.isEmpty, groups.contains(own), group == nil || own == group else { return false }
            if LegadoSourcePolicy.isLegado(ext), !LegadoSourcePolicy.isRunnable(ext) { return false }
            return isAllowed(ext, session: session, currentPackageId: currentPackageId)
        }
    }

    /// Tiện ích NSFW: chỉ khi người đọc gọi đúng tên, hoặc chính là tiện ích của truyện đang đọc.
    static func isAllowed(_ ext: Extension, session: AISourceSession, currentPackageId: String?) -> Bool {
        ext.packageId == currentPackageId || !ExtensionNsfwCache.shared.isNsfw(ext) || session.isMentioned(ext)
    }

    /// Tìm theo tên AI đưa: trùng hẳn trước, rồi tới tên chứa nó.
    static func named(_ name: String, in list: [Extension]) -> Extension? {
        let key = normalized(name)
        guard !key.isEmpty else { return nil }
        return list.first { normalized($0.name) == key } ?? list.first { normalized($0.name).contains(key) }
    }

    static func canSearch(_ ext: Extension) -> Bool {
        LegadoSourcePolicy.isLegado(ext)
            ? LegadoSourcePolicy.isSearchable(ext)
            : ExtensionManager.shared.hasScript(localPath: ext.localPath, scriptKey: "search")
    }

    private static func normalized(_ name: String) -> String {
        name.precomposedStringWithCanonicalMapping.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

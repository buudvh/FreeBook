import Foundation

/// Metadata của một gói tiện ích **đã giải nén** (`plugin.json` ở thư mục chính) theo đúng cách đọc của
/// `ExtensionManager.installFromLocalZip`. Tách ra để bước hỏi trước khi cài của trình duyệt
/// (`ExtensionZipImporter.preview`) hiện đúng tên / `packageId` / phiên bản mà bước cài sẽ ghi — hai nơi không tự suy riêng.
struct ExtensionLocalManifest: Sendable {
    let packageId: String
    let name: String
    let author: String
    let version: Int
    let sourceUrl: String
    let iconUrl: String?
    let desc: String?
    let type: String
    let locale: String

    /// Đọc `plugin.json` ở `mainFolder` (khoá trong `metadata` nếu có, không thì ở gốc). Thiếu `packageId` ⇒ suy từ tên.
    static func read(mainFolder: URL) throws -> ExtensionLocalManifest {
        guard let json = ExtensionPackageReader.manifest(localPath: mainFolder.path) else {
            throw NSError(domain: "ExtensionManager", code: -4, userInfo: [NSLocalizedDescriptionKey: "Tệp plugin.json không hợp lệ"])
        }

        let meta = json["metadata"] as? [String: Any] ?? json
        let name = (meta["name"] as? String) ?? (json["name"] as? String) ?? "Tiện ích Import"

        var version = 1
        if let v = meta["version"] as? Int { version = v }
        else if let vs = meta["version"] as? String, let vi = Int(vs) { version = vi }

        let packageId: String
        if let rawPkg = meta["packageId"] as? String, !rawPkg.isEmpty {
            packageId = rawPkg
        } else {
            packageId = name.lowercased()
                .replacingOccurrences(of: " ", with: "_")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        return ExtensionLocalManifest(
            packageId: packageId,
            name: name,
            author: (meta["author"] as? String) ?? "",
            version: version,
            sourceUrl: (meta["source"] as? String) ?? "",
            iconUrl: meta["icon"] as? String,
            desc: meta["description"] as? String,
            type: (meta["type"] as? String) ?? ExtensionType.novel,
            locale: (meta["locale"] as? String) ?? (meta["language"] as? String) ?? "vi_VN"
        )
    }
}

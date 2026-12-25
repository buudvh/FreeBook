import Foundation

/// Cài / cập nhật một tiện ích từ kho: tải gói, đọc `plugin.json` vừa cài, ghi bản ghi. Dùng chung cho màn Quản lý tiện ích
/// và trang "Thêm công cụ" của AI.
enum ExtensionCatalogInstaller {
    /// Lỗi của một lượt cài/cập nhật của kho.
    struct Failure: Sendable {
        let name: String
        /// Câu báo lỗi đầy đủ, để hiện thẳng cho người dùng.
        let message: String
        /// Gói dùng định dạng mã hoá mới mà app chưa đọc được (`ExtensionScriptDecoder.isUnsupportedFormat`).
        let isUnsupportedFormat: Bool
        /// Lỗi xảy ra trước khi thư mục cài bị đụng tới và máy đang có bản cài ⇒ bản đó còn nguyên.
        let keptInstalledCopy: Bool

        /// Lỗi tải/giải nén/giải mã: `ExtensionPackageInstaller` chỉ thay thư mục cài khi mọi bước đã xong.
        static func installFailed(name: String, error: Error, hadInstalledCopy: Bool) -> Failure {
            let isUnsupported = ExtensionScriptDecoder.isUnsupportedFormat(error)
            var message = isUnsupported
                ? "\(name) dùng định dạng mã hoá mới, Tàng Công Các chưa đọc được."
                : "Lỗi cài đặt/cập nhật \(name): \(error.localizedDescription)"
            if hadInstalledCopy {
                if !message.hasSuffix(".") { message += "." }
                message += " Bản đang cài vẫn giữ nguyên."
            }
            return Failure(name: name, message: message, isUnsupportedFormat: isUnsupported, keptInstalledCopy: hadInstalledCopy)
        }
    }

    /// Cài/cập nhật một tiện ích của kho. Thất bại ⇒ trả lỗi; xong ⇒ `nil`.
    @discardableResult
    static func install(_ ext: Extension) async -> Failure? {
        // Làm mới kho không còn ghi đè bản ghi đã cài, nên đường dẫn zip mới nhất nằm ở cache registry.
        let storedDownloadUrl = await registryDownloadUrl(for: ext) ?? ext.downloadUrl
        let downloadUrl = storedDownloadUrl.isEmpty ? ext.sourceUrl : storedDownloadUrl
        let targetVersion = ext.remoteVersion ?? (ext.version > 0 ? ext.version : 1)
        let finalItem = ExtensionRegistryItem(
            name: ext.name,
            author: ext.author,
            path: downloadUrl,
            version: targetVersion,
            source: ext.sourceUrl,
            icon: ext.iconUrl,
            description: ext.desc,
            type: ext.type,
            locale: ext.locale
        )
        // Đang cập nhật bản đã cài: bản ghi có thư mục và thư mục đó còn trên máy.
        let hadInstalledCopy = ext.isInstalled && FileManager.default.fileExists(atPath: ext.localPath)

        await MainActor.run {
            ExtensionManager.shared.loadingStates[ext.packageId] = true
        }

        do {
            let localFolder = try await ExtensionManager.shared.install(item: finalItem, packageId: ext.packageId)

            var localLocale = ext.locale
            var localType = ext.type
            var localVersion = targetVersion
            var localAuthor = ext.author
            var localSource = ext.sourceUrl

            if let meta = ExtensionPackageReader.metadata(localPath: localFolder) {
                if let v = meta["source"] as? String, !v.isEmpty { localSource = v }
                if let v = meta["locale"] as? String, !v.isEmpty { localLocale = v }
                if let v = meta["type"] as? String, !v.isEmpty { localType = v }
                if let v = meta["version"] as? Int { localVersion = v }
                else if let vs = meta["version"] as? String, let vi = Int(vs) { localVersion = vi }
                if let v = meta["author"] as? String, !v.isEmpty { localAuthor = v }
            }

            return await MainActor.run { () -> Failure? in
                // `configJson: nil` ⇒ coordinator giữ cấu hình hiện có khi cập nhật (cài mới ⇒ "{}"); ghim,
                // lần dùng, `installedAt` và localStorage cũng được giữ — `ext` chỉ là ảnh chụp, có thể đã cũ.
                let cmd = UpsertExtensionCommand(
                    packageId: ext.packageId,
                    name: ext.name,
                    author: localAuthor,
                    version: localVersion,
                    remoteVersion: targetVersion,
                    sourceUrl: localSource,
                    iconUrl: ext.iconUrl,
                    desc: ext.desc,
                    type: localType,
                    locale: localLocale,
                    localPath: localFolder,
                    downloadUrl: storedDownloadUrl,
                    configJson: nil,
                    repositoryUrl: ext.repositoryUrl,
                    installOrigin: Extension.installOriginRepository
                )
                let result = ExtensionTransactionCoordinator.shared.upsertExtension(command: cmd)
                var failure: Failure?
                if case .failure(let err) = result {
                    // File đã được thay ⇒ không còn "bản đang cài giữ nguyên".
                    let message = "Lỗi lưu tiện ích \(ext.name): \(err.localizedDescription)"
                    failure = Failure(name: ext.name, message: message, isUnsupportedFormat: false, keptInstalledCopy: false)
                }
                ExtensionManager.shared.loadingStates[ext.packageId] = false

                NotificationCenter.default.post(
                    name: NSNotification.Name("extensionDidUpdate"),
                    object: nil,
                    userInfo: ["packageId": ext.packageId]
                )
                return failure
            }
        } catch {
            let failure = Failure.installFailed(name: ext.name, error: error, hadInstalledCopy: hadInstalledCopy)
            await MainActor.run {
                ExtensionManager.shared.loadingStates[ext.packageId] = false
            }
            return failure
        }
    }

    /// `path` của dòng registry khớp tiện ích (tên + tác giả, 1.3.753) trong cache của kho đã cài nó; `nil` nếu không có.
    @MainActor
    private static func registryDownloadUrl(for ext: Extension) -> String? {
        guard let item = ExtensionLibraryRepository.shared.registryItem(for: ext), !item.path.isEmpty else { return nil }
        return item.path
    }
}

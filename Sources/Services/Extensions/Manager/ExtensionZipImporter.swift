import Foundation

/// Cài một tiện ích từ **file `.zip` trên máy**: `ExtensionManager.installFromLocalZip` (giải nén + kiểm `plugin.json` +
/// giải mã ở thư mục tạm, ghi gói ở bước cuối) rồi ghi bản ghi qua `ExtensionTransactionCoordinator` (file trước, bản ghi
/// sau). Một đường cho nút "Import zip" của màn quản lý tiện ích (`RepositoryManagerView.importExtensionFromZip`) và file
/// `.zip` tải về từ trình duyệt.
///
/// Không toast (`SERVICE_TOAST_COUPLING`): người gọi hiện kết quả.
@MainActor
enum ExtensionZipImporter {
    struct Installed: Sendable {
        let packageId: String
        let name: String
        let version: Int
    }

    /// Gói trong zip trước khi cài (`preview`) — cho hộp hỏi của trình duyệt.
    struct Preview: Sendable {
        let packageId: String
        let name: String
        let version: Int
        /// Bản đang cài cùng `packageId` (`nil` = chưa cài): cài là thay bản này (`upsertExtension` theo `packageId`).
        let installedVersion: Int?
    }

    enum ImportError: LocalizedError {
        /// Gói đã ghi vào `extensions/` nhưng ghi bản ghi lỗi.
        case saveFailed(String)

        var errorDescription: String? {
            switch self {
            case .saveFailed(let reason): return "Lỗi lưu tiện ích import: \(reason)"
            }
        }
    }

    /// Trên `ExtensionManager.installFromLocalZip` — lỗi giải nén / `plugin.json` ném nguyên văn.
    static func install(zipAt url: URL) async throws -> Installed {
        let result = try await ExtensionManager.shared.installFromLocalZip(fileUrl: url)
        // File đã nằm trong `extensions/` ⇒ mới ghi bản ghi (file trước, bản ghi sau).
        let cmd = UpsertExtensionCommand(
            packageId: result.packageId,
            name: result.name,
            author: result.author,
            version: result.version,
            remoteVersion: result.version,
            sourceUrl: result.sourceUrl,
            iconUrl: result.iconUrl,
            desc: result.desc,
            type: result.type,
            locale: result.locale,
            localPath: result.mainFolderPath,
            downloadUrl: "",
            configJson: nil,
            repositoryUrl: nil,
            installOrigin: Extension.installOriginImportZip
        )
        switch ExtensionTransactionCoordinator.shared.upsertExtension(command: cmd) {
        case .success:
            AppLogger.shared.log("✅ [ExtensionZip] Đã cài tiện ích từ zip: \(result.packageId) v\(result.version)")
            return Installed(packageId: result.packageId, name: result.name, version: result.version)
        case .failure(let err):
            AppLogger.shared.log("❌ [ExtensionZip] Lỗi lưu bản ghi tiện ích \(result.packageId): \(err.localizedDescription)")
            throw ImportError.saveFailed(err.localizedDescription)
        }
    }

    /// Đọc gói trong zip **không cài**: giải nén ở thư mục tạm như `install` (`withStagedPackage`, xoá khi xong), đọc
    /// `plugin.json` bằng đúng cách của bước cài (`ExtensionLocalManifest`) và tra bản đang cài. Chạy ngoài main. Lỗi
    /// thiếu `plugin.json` ném nguyên văn (`isMissingManifest`).
    nonisolated static func preview(zipAt url: URL) async throws -> Preview {
        try await Task.detached(priority: .userInitiated) {
            let manifest = try ExtensionPackageInstaller.withStagedPackage(archive: url) { _, mainFolder in
                try ExtensionLocalManifest.read(mainFolder: mainFolder)
            }
            return Preview(
                packageId: manifest.packageId,
                name: manifest.name,
                version: manifest.version,
                installedVersion: ExtensionLibraryRepository.snapshot(packageId: manifest.packageId)?.version
            )
        }.value
    }

    /// Lỗi "không có `plugin.json`" của `ExtensionPackageInstaller.withStagedPackage` (domain `ExtensionManager`, mã -3):
    /// zip không phải gói tiện ích — trình duyệt chuyển sang nhập vào Kệ.
    nonisolated static func isMissingManifest(_ error: Error) -> Bool {
        let nsError = error as NSError
        return nsError.domain == "ExtensionManager" && nsError.code == -3
    }

    /// Lọc nhanh trước khi giải nén cả file: tên entry của zip nằm nguyên văn (không nén) ở central directory cuối file
    /// và ở header từng entry ⇒ không thấy chuỗi `plugin.json` trong phần đuôi thì chắc chắn không phải gói tiện ích (zip
    /// truyện tranh / phim vài GB khỏi bị giải nén hai lần). Thấy ⇒ **có thể** là gói: `preview` mới là phép dò thật
    /// (`plugin.json` ở gốc hoặc thư mục con một cấp — `ExtensionPackageInstaller.findMainFolder`), lỗi -3 thì quay về Kệ.
    /// Chỉ đọc tối đa `tailBytes` cuối file — đọc đĩa đồng bộ, gọi ngoài main.
    nonisolated static func mayContainManifest(zipAt url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        guard let size = try? handle.seekToEnd() else { return false }
        let start = size > tailBytes ? size - tailBytes : 0
        guard (try? handle.seek(toOffset: start)) != nil,
              let tail = try? handle.readToEnd() else { return false }
        return tail.range(of: Data(manifestFileName.utf8)) != nil
    }

    /// Central directory cỡ ~80 byte mỗi entry ⇒ 4 MB đủ cho hàng chục nghìn entry; gói tiện ích thường chỉ vài chục KB
    /// (đọc trọn file).
    private nonisolated static let tailBytes: UInt64 = 4 * 1024 * 1024
    private nonisolated static let manifestFileName = "plugin.json"
}

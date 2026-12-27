import Combine
import CryptoKit
import Foundation
import SwiftData

/// Tải phim, truyện tranh, nhạc nền, giọng NghiTTS **nhập từ máy** lên Drive (đã mã hoá) và tải về lại. Bản sao lưu thường
/// không gói các file này vì quá nặng; ở đây mỗi file chỉ lên Drive một lần.
///
/// Chạy lần lượt từng file (`+Transfers`), khoá bằng mật khẩu người dùng đặt (`+Password`). Chỉ chạy khi app đang mở; đứt
/// giữa chừng thì lần sau tải tiếp. Dịch vụ không hiện toast: `notice` do `MainTabView` hiện.
@MainActor
final class MediaBackupCoordinator: ObservableObject {
    static let shared = MediaBackupCoordinator()

    /// Còn thiếu gì trước khi dùng được Drive.
    enum Gate: Equatable {
        case notConfigured
        case signedOut
        /// Chưa đọc được Drive nên chưa biết đã có mật khẩu hay chưa.
        case unknown
        case needsNewPassword
        case needsPassword
        case ready
    }

    enum Direction: Equatable { case upload, download }

    struct ActiveTransfer: Equatable {
        let entryId: String
        let direction: Direction
        /// 0…1 của cả hàng (mọi tập trong lượt).
        var fraction: Double
    }

    struct Notice: Equatable {
        let message: String
        let isError: Bool
    }

    @Published var entries: [MediaBackupEntry] = []
    @Published var gate: Gate = .unknown
    @Published var isRefreshing = false
    @Published var hasLoaded = false
    @Published var active: ActiveTransfer?
    @Published var notice: Notice?
    /// Vừa đặt xong file vào máy: `bookId` của phim / truyện (màn đang mở nạp lại).
    let installed = PassthroughSubject<String, Never>()

    var state = MediaBackupLocalState.load()
    /// Khoá trên Drive ở lần đọc gần nhất.
    var remoteEnvelope: MediaBackupEnvelope?
    var remoteEnvelopeFileId: String?
    var transferTask: Task<Void, Never>?

    private init() {}

    var isTransferring: Bool { transferTask != nil }

    // MARK: - Số liệu cho màn hình

    private var trackedParts: [MediaBackupEntry.Part] { entries.filter { !$0.isDetached }.flatMap(\.parts) }
    var totalCount: Int { trackedParts.count }
    var uploadedCount: Int { trackedParts.filter(\.isUploaded).count }
    var totalBytes: Int64 { trackedParts.reduce(0) { $0 + $1.bytes } }
    var uploadedBytes: Int64 { trackedParts.filter(\.isUploaded).reduce(0) { $0 + $1.bytes } }
    var pendingCount: Int { entries.reduce(0) { $0 + $1.pendingUploads.count } }
    var missingCount: Int { entries.reduce(0) { $0 + $1.missingParts.count } }
    var missingBytes: Int64 { entries.reduce(0) { $0 + $1.missingParts.reduce(0) { $0 + $1.bytes } } }
    var downloadableCount: Int { entries.reduce(0) { $0 + $1.downloadableParts.count } }

    func entry(bookId: String) -> MediaBackupEntry? {
        entries.first { $0.ownerId == bookId && !$0.isDetached }
    }

    // MARK: - Làm mới

    /// Đối chiếu với danh sách Drive đã nhớ, không cần mạng.
    func rescan(container: ModelContainer) async {
        let remoteFiles = state.remoteFiles
        let seenKeys = state.seenKeys
        let scanned = await Task.detached(priority: .userInitiated) {
            let books = MediaBackupScanner.localBooks(container: container)
            return await MediaBackupScanner.entries(books: books, remoteFiles: remoteFiles, seenKeys: seenKeys)
        }.value
        if entries != scanned { entries = scanned }
        hasLoaded = true
        let localKeys = scanned.flatMap(\.parts).filter(\.isLocal).map(\.key)
        if !state.seenKeys.isSuperset(of: localKeys) {
            state.seenKeys.formUnion(localKeys)
            state.save()
        }
    }

    /// Đọc lại Drive rồi đối chiếu. Trả lỗi (nếu có) cho nơi gọi tự quyết định có báo hay không.
    @discardableResult
    func refresh(container: ModelContainer) async -> Error? {
        await rescan(container: container)
        guard !isRefreshing else { return nil }
        guard GoogleDriveConfiguration.isConfigured else {
            gate = .notConfigured
            return nil
        }
        guard GoogleDriveTokenStore.hasRefreshToken else {
            gate = .signedOut
            return nil
        }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            try await reloadRemote()
            await rescan(container: container)
            return nil
        } catch {
            AppLogger.shared.log("❌ [MediaBackup] Không đọc được Drive: \(error.localizedDescription)")
            return error
        }
    }

    private func reloadRemote() async throws {
        let client = MediaBackupDriveClient.shared
        let listed = try await client.list()
        // Danh sách xếp cũ trước ⇒ file khoá đầu tiên là bản gốc.
        if let vault = listed.first(where: { $0.name == MediaBackupDriveClient.vaultFileName }) {
            let data = try await client.readSmallFile(id: vault.id)
            remoteEnvelope = try JSONDecoder().decode(MediaBackupEnvelope.self, from: data)
            remoteEnvelopeFileId = vault.id
        } else {
            remoteEnvelope = nil
            remoteEnvelopeFileId = nil
        }
        try await resolveGate()
        guard gate == .ready, let key = MediaBackupKeyStore.load()?.key else { return }
        let files = await Task.detached(priority: .userInitiated) {
            listed.compactMap { entry -> MediaBackupRemoteFile? in
                guard let description = entry.description, let bytes = Int64(entry.size ?? ""), bytes > 0,
                      let metadata = MediaBackupCipher.openMetadata(description, masterKey: key) else { return nil }
                return MediaBackupRemoteFile(
                    id: entry.id, byteCount: bytes, createdAt: entry.createdTime.flatMap(Self.parseDate) ?? .distantPast,
                    metadata: metadata
                )
            }
        }.value
        if state.remoteFiles != files {
            state.remoteFiles = files
            state.save()
        }
    }

    private nonisolated static func parseDate(_ text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: text) ?? ISO8601DateFormatter().date(from: text)
    }

    /// Đăng xuất / đổi tài khoản Drive: bỏ danh sách của tài khoản cũ. Khoá giữ lại, đối chiếu lại ở lần đọc sau.
    func driveAccountChanged() {
        transferTask?.cancel()
        remoteEnvelope = nil
        remoteEnvelopeFileId = nil
        gate = .unknown
        state.remoteFiles = []
        state.uploadSessions = [:]
        state.needsContinuation = false
        state.save()
        entries = []
        hasLoaded = false
        Task { await MediaBackupDriveClient.shared.resetCache() }
    }
}

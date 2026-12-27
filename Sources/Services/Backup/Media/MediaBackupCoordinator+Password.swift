import CryptoKit
import Foundation
import SwiftData

/// Mật khẩu mở khoá gốc. Khoá gốc ngẫu nhiên, sinh một lần; trên Drive chỉ có bản bọc bằng mật khẩu.
extension MediaBackupCoordinator {
    enum PasswordFailure: LocalizedError {
        case driveUnreadable
        case alreadySet
        case locked

        var errorDescription: String? {
            switch self {
            case .driveUnreadable: return "Chưa đọc được Google Drive, hãy thử lại"
            case .alreadySet: return "Drive đã có mật khẩu từ trước, hãy nhập mật khẩu cũ"
            case .locked: return "Hãy nhập mật khẩu trước"
            }
        }
    }

    /// Gọi sau khi đọc khoá trên Drive.
    func resolveGate() async throws {
        let stored = MediaBackupKeyStore.load()
        guard let remoteEnvelope else {
            // Drive mất file khoá (người dùng xoá thư mục, đổi tài khoản) mà máy còn khoá ⇒ đặt lại bản bọc cũ.
            if let stored {
                try await uploadEnvelope(stored.envelope)
                gate = .ready
            } else {
                gate = .needsNewPassword
            }
            return
        }
        gate = stored?.envelope == remoteEnvelope ? .ready : .needsPassword
    }

    /// Đặt mật khẩu lần đầu.
    func createPassword(_ password: String, container: ModelContainer) async throws {
        // Đọc lại Drive ngay trước khi ghi: máy khác có thể vừa đặt mật khẩu, ghi đè là mất hết file cũ.
        while isRefreshing { try await Task.sleep(for: .milliseconds(200)) }
        if let error = await refresh(container: container) { throw error }
        switch gate {
        case .needsNewPassword: break
        case .needsPassword, .ready: throw PasswordFailure.alreadySet
        default: throw PasswordFailure.driveUnreadable
        }
        let key = SymmetricKey(size: .bits256)
        let envelope = try await Task.detached(priority: .userInitiated) {
            try MediaBackupEnvelope.wrap(key, password: password)
        }.value
        try await uploadEnvelope(envelope)
        try MediaBackupKeyStore.save(key: key, envelope: envelope)
        gate = .ready
        AppLogger.shared.log("🔐 [MediaBackup] Đã đặt mật khẩu mã hoá phim, nhạc")
        await refresh(container: container)
    }

    /// Nhập mật khẩu trên máy mới.
    func unlock(_ password: String, container: ModelContainer) async throws {
        guard let envelope = remoteEnvelope else { throw PasswordFailure.driveUnreadable }
        let key = try await Task.detached(priority: .userInitiated) { try envelope.unwrap(password: password) }.value
        try MediaBackupKeyStore.save(key: key, envelope: envelope)
        gate = .ready
        AppLogger.shared.log("🔐 [MediaBackup] Đã mở khoá phim, nhạc trên Drive")
        await refresh(container: container)
    }

    /// Đổi mật khẩu trên máy đang mở được: bọc lại khoá gốc, các file trên Drive giữ nguyên.
    func changePassword(_ password: String) async throws {
        guard gate == .ready, let stored = MediaBackupKeyStore.load() else { throw PasswordFailure.locked }
        let key = stored.key
        let envelope = try await Task.detached(priority: .userInitiated) {
            try MediaBackupEnvelope.wrap(key, password: password)
        }.value
        try await uploadEnvelope(envelope)
        try MediaBackupKeyStore.save(key: key, envelope: envelope)
        AppLogger.shared.log("🔐 [MediaBackup] Đã đổi mật khẩu mã hoá phim, nhạc")
    }

    private func uploadEnvelope(_ envelope: MediaBackupEnvelope) async throws {
        try await MediaBackupDriveClient.shared.writeSmallFile(
            name: MediaBackupDriveClient.vaultFileName,
            data: try JSONEncoder().encode(envelope),
            replacing: remoteEnvelopeFileId
        )
        remoteEnvelope = envelope
    }
}

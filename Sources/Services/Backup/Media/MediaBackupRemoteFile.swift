import Foundation

/// Một file đã mã hoá trên Drive kèm mô tả đã giải mã.
struct MediaBackupRemoteFile: Codable, Sendable, Equatable {
    let id: String
    /// Cỡ của file đã mã hoá trên Drive.
    let byteCount: Int64
    let createdAt: Date
    let metadata: MediaBackupMetadata
}

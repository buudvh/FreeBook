import Foundation

/// Một hàng của màn "Phim, nhạc trên Drive": một phim (nhiều tập), một truyện tranh, một file nhạc hoặc một giọng.
struct MediaBackupEntry: Identifiable, Sendable, Equatable {
    struct Part: Sendable, Equatable {
        let metadata: MediaBackupMetadata
        /// File có trên máy.
        let isLocal: Bool
        let remote: MediaBackupRemoteFile?

        var key: String { metadata.key }

        /// Trên Drive có đúng bản đang nằm trên máy.
        var isUploaded: Bool {
            guard let remote else { return false }
            return !isLocal || remote.metadata.sourceBytes == metadata.sourceBytes
        }

        var bytes: Int64 { isLocal ? metadata.sourceBytes : (remote?.metadata.sourceBytes ?? 0) }
    }

    enum Status: Sendable, Equatable {
        case uploaded
        case notUploaded
        /// Thiếu file trên máy, Drive có bản tải về được.
        case missingOnDevice
        /// Thiếu file trên máy và Drive cũng không có.
        case missingEverywhere
        /// Đã xoá trong app, bản trên Drive vẫn còn.
        case driveOnly
    }

    let kind: MediaBackupMetadata.Kind
    let ownerId: String
    let title: String
    let parts: [Part]
    /// Mục không còn trong app (đã xoá, hoặc máy mới chưa khôi phục bản sao lưu) ⇒ không tính vào tổng, không tự tải về.
    let isDetached: Bool

    var id: String { "\(kind.rawValue)|\(ownerId)" }
    var bytes: Int64 { parts.reduce(0) { $0 + $1.bytes } }

    var pendingUploads: [Part] { isDetached ? [] : parts.filter { $0.isLocal && !$0.isUploaded } }
    var missingParts: [Part] { isDetached ? [] : parts.filter { !$0.isLocal } }
    var downloadableParts: [Part] { missingParts.filter { $0.remote != nil } }

    var status: Status {
        if isDetached { return .driveOnly }
        if !missingParts.isEmpty { return downloadableParts.isEmpty ? .missingEverywhere : .missingOnDevice }
        return pendingUploads.isEmpty ? .uploaded : .notUploaded
    }
}

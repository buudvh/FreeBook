import Foundation

/// Mô tả một file trên Drive: ghi **mã hoá** vào trường `description` của file nên tên phim không lộ trên Drive.
struct MediaBackupMetadata: Codable, Sendable, Equatable {
    enum Kind: String, Codable, Sendable, CaseIterable {
        case video
        case comic
        case music
        case nghiVoice

        var displayName: String {
            switch self {
            case .video: return "Phim"
            case .comic: return "Truyện tranh"
            case .music: return "Nhạc nền"
            case .nghiVoice: return "Giọng NghiTTS"
            }
        }

        var systemImage: String {
            switch self {
            case .video: return "film"
            case .comic: return "book"
            case .music: return "music.note"
            case .nghiVoice: return "mic"
            }
        }
    }

    let kind: Kind
    /// `bookId` (phim, truyện tranh), tên file (nhạc nền) hoặc id giọng.
    let ownerId: String
    /// Chỉ số tập của phim; loại khác luôn 0.
    let part: Int
    let ownerTitle: String
    let partTitle: String
    /// Đuôi file gốc (phim); loại đóng ZIP để `zip`.
    let fileExtension: String
    /// Tổng dung lượng dữ liệu gốc: khác số này ⇒ file trên máy đã đổi, phải tải lên lại.
    let sourceBytes: Int64

    var key: String { Self.key(kind: kind, ownerId: ownerId, part: part) }

    static func key(kind: Kind, ownerId: String, part: Int) -> String {
        "\(kind.rawValue)|\(ownerId)|\(part)"
    }
}

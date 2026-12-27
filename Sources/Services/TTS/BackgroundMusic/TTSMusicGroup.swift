import Foundation

/// Nhóm tiếng nền ở màn "Nhạc nền". `downloaded` và `custom` không có trong danh sách tải.
enum TTSMusicGroup: String, Decodable, CaseIterable, Identifiable, Sendable {
    case downloaded, east, west, mood, nature, vietnam, indoor, custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .downloaded: return "Đã tải"
        case .east: return "Cổ trang"
        case .west: return "Hiện đại"
        case .mood: return "Cảm xúc"
        case .nature: return "Thiên nhiên"
        case .vietnam: return "Việt Nam"
        case .indoor: return "Trong nhà"
        case .custom: return "File của tôi"
        }
    }

    var systemImage: String {
        switch self {
        case .downloaded: return "arrow.down.circle"
        case .east: return "mountain.2"
        case .west: return "pianokeys"
        case .mood: return "heart"
        case .nature: return "leaf"
        case .vietnam: return "star"
        case .indoor: return "house"
        case .custom: return "music.note"
        }
    }
}

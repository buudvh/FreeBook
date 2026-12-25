import Foundation

/// Thứ một tiện ích công cụ xin dùng (`needs` trong `plugin.json`). App chỉ đưa thứ vừa được khai **vừa** đang bật.
public enum AIExtensionToolNeed: String, Codable, CaseIterable, Sendable, Identifiable {
    case network
    case book
    case chapter
    case names

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .network: return "Mạng"
        case .book: return "Thông tin truyện"
        case .chapter: return "Nội dung chương đang đọc"
        case .names: return "Name của truyện"
        }
    }

    public var detail: String {
        switch self {
        case .network: return "Mở trang web, kể cả bằng trình duyệt ẩn"
        case .book: return "Tên truyện, tác giả, nguồn, số chương đang đọc"
        case .chapter: return "Chữ gốc của chương đang mở"
        case .names: return "Danh sách Name riêng của truyện này"
        }
    }

    /// Tiện ích có mạng thì nội dung chương và Name mặc định tắt, để không tự đi ra ngoài máy.
    public func isOnByDefault(usesNetwork: Bool) -> Bool {
        switch self {
        case .network, .book: return true
        case .chapter, .names: return !usesNetwork
        }
    }
}

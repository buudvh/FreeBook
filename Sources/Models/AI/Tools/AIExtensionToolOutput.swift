import Foundation

/// Phần kết quả của công cụ mà **app** vẽ ra trong khung chat (chữ cho AI đi riêng). Lưu trong `AIToolStep` để mở lại phiên
/// cũ vẫn thấy.
public struct AIExtensionToolOutput: Codable, Sendable, Equatable {
    /// Một trang web. AI chỉ nhận `id`; link thật app giữ, nên AI không tự bịa được địa chỉ.
    public struct Link: Codable, Sendable, Equatable, Hashable, Identifiable {
        /// Link bấm mở trong câu trả lời: `[Tên trang](tcc-web:<id>)`.
        static let scheme = "tcc-web"

        public let id: String
        public let title: String
        public let url: String
        public let summary: String

        init(title: String, url: String, summary: String) {
            id = String(url.sha256().prefix(8))
            self.title = title
            self.url = url
            self.summary = summary
        }

        public var host: String {
            let host = URL(string: url)?.host ?? url
            return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        }

        static func id(from url: URL) -> String? {
            guard url.scheme == scheme else { return nil }
            return String(url.absoluteString.dropFirst(scheme.count + 1))
        }
    }

    public struct Picture: Codable, Sendable, Equatable {
        public let title: String
        public let url: String
        /// Trang chứa ảnh, dùng làm `Referer`.
        public let page: String
    }

    public struct Table: Codable, Sendable, Equatable {
        public let columns: [String]
        public let rows: [[String]]
    }

    /// Trang đòi captcha / đăng nhập: người đọc tự mở, app không vượt hộ.
    public struct Verification: Codable, Sendable, Equatable {
        public let title: String
        public let text: String
        public let button: String
        public let url: String
    }

    public var links: [Link] = []
    public var pictures: [Picture] = []
    public var table: Table?
    public var verification: Verification?

    public init() {}

    public var isEmpty: Bool {
        links.isEmpty && pictures.isEmpty && table == nil && verification == nil
    }
}

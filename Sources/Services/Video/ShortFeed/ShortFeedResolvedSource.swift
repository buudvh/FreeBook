import Foundation

/// Link phát đã phân giải của một trang feed: kết quả `VideoSourceResolver` (phương án đang dùng + dự phòng), track gốc và
/// thời điểm phân giải.
///
/// Link phát của nguồn video ngắn thường **ký kèm hạn** (Douyin, CDN có token) ⇒ quá `lifetime` (10 phút) mà video chưa
/// bắt đầu phát thì feed phân giải lại trước khi phát (`isExpired`). Video đang phát dở thì giữ — AVPlayer đã có phiên.
struct ShortFeedResolvedSource {
    static let lifetime: TimeInterval = 10 * 60

    private(set) var resolution: VideoSourceResolution
    let track: VideoTrack
    let resolvedAt: Date

    init(resolution: VideoSourceResolution, track: VideoTrack, resolvedAt: Date = Date()) {
        self.resolution = resolution
        self.track = track
        self.resolvedAt = resolvedAt
    }

    var plan: VideoPlaybackPlan { resolution.current.plan }

    var isEmbed: Bool {
        if case .embed = plan { return true }
        return false
    }

    func isExpired(now: Date = Date()) -> Bool {
        now.timeIntervalSince(resolvedAt) > Self.lifetime
    }

    /// Phương án dự phòng kế (item lỗi phát); hết ⇒ `false`, giữ nguyên.
    mutating func advance() -> Bool {
        resolution.advance() != nil
    }

    /// Nội dung trang nhúng (`VideoEmbedWebView`) khi phương án là `.embed` — cùng luật với trình phát phim: chỉ
    /// `User-Agent` và `Referer` của track tới được trang; thiếu Referer ⇒ trang / host chứa khung nhúng.
    var embedContent: VideoPlaybackSession.EmbedContent? {
        guard case .embed(let url, let html, let baseURL) = plan else { return nil }
        let userAgent = Self.header("User-Agent", in: track.headers)
        if let url {
            let referer = Self.header("Referer", in: track.headers) ?? baseURL?.absoluteString
            return .page(url, referer: referer, userAgent: userAgent)
        }
        if let html, !html.isEmpty {
            return .html(html, baseURL: baseURL, userAgent: userAgent)
        }
        return nil
    }

    /// Mô tả nguồn cho log — không có URL đầy đủ.
    var diagnostics: String { resolution.diagnostics }

    /// Giá trị header (tên không phân biệt hoa thường), bỏ giá trị rỗng — như `VideoPlaybackSession.headerValue`.
    private static func header(_ name: String, in headers: [String: String]) -> String? {
        headers.first {
            $0.key.caseInsensitiveCompare(name) == .orderedSame && !$0.value.trimmingCharacters(in: .whitespaces).isEmpty
        }?.value
    }
}

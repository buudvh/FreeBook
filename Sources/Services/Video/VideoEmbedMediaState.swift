import Foundation

/// Trạng thái video chính của trang nhúng, `VideoEmbedControlScript` gửi về từ một frame.
struct VideoEmbedMediaState: Equatable {
    /// Mã của frame gửi (`WKFrameInfo` không so sánh được).
    let frameId: String
    /// Phim đang phát được app điều khiển; `false` = đang quảng cáo, đổi nguồn hoặc frame đã đi.
    let isAvailable: Bool
    let seconds: Double
    let duration: Double
    let buffered: Double
    let isPlaying: Bool
    let isWaiting: Bool
    let hasEnded: Bool
    let videoSize: CGSize

    init?(message: [String: Any]) {
        guard let id = message["id"] as? String, let available = message["available"] as? Bool else { return nil }
        func number(_ key: String) -> Double {
            guard let value = (message[key] as? NSNumber)?.doubleValue, value.isFinite else { return 0 }
            return max(0, value)
        }
        frameId = id
        isAvailable = available
        seconds = number("seconds")
        duration = number("duration")
        buffered = number("buffered")
        isPlaying = message["playing"] as? Bool ?? false
        isWaiting = message["waiting"] as? Bool ?? false
        hasEnded = message["ended"] as? Bool ?? false
        videoSize = CGSize(width: number("width"), height: number("height"))
    }
}

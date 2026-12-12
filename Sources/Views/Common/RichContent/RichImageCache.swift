import UIKit

/// Bộ đệm + tải ảnh của `RichRemoteImage` / `RichImageViewer`.
///
/// Ngoài ảnh (`NSCache`, nhả được khi thiếu RAM / quá 120 ảnh) còn nhớ **cỡ điểm ảnh** của mọi ảnh đã tải, không bao giờ nhả
/// (1.3.1296, anh Bửu: "bấm xem video scroll bị chạy bậy"): hàng `LazyVStack` của bài bị gỡ rồi dựng lại sau khi ảnh đã bị
/// nhả vẫn mở ô chờ **đúng cỡ ảnh** thay vì ô 180pt rồi nhảy theo ảnh.
final class RichImageCache: @unchecked Sendable {
    static let shared = RichImageCache()
    private let cache = NSCache<NSString, UIImage>()
    private let sizeLock = NSLock()
    private var pixelSizes: [String: CGSize] = [:]

    private init() {
        cache.countLimit = 120
    }

    func image(for url: String) -> UIImage? {
        cache.object(forKey: url as NSString)
    }

    /// Cỡ điểm ảnh của ảnh đã tải (kể cả khi bộ đệm ảnh đã nhả); `nil` = chưa tải lần nào.
    func pixelSize(for url: String) -> CGSize? {
        if let image = image(for: url) { return Self.pixelSize(of: image) }
        return sizeLock.withLock { pixelSizes[url] }
    }

    /// Ảnh tải bằng `UIImage(data:)` có `scale` 1 ⇒ điểm ảnh = điểm.
    static func pixelSize(of image: UIImage) -> CGSize {
        CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
    }

    func load(url: String, headers: [String: String]) async -> UIImage? {
        guard let target = URL(string: url) else { return nil }
        var request = URLRequest(url: target)
        request.timeoutInterval = 30
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) { return nil }
            guard let image = UIImage(data: data) else { return nil }
            cache.setObject(image, forKey: url as NSString)
            let size = Self.pixelSize(of: image)
            if size.width > 0, size.height > 0 {
                sizeLock.withLock { pixelSizes[url] = size }
            }
            return image
        } catch {
            return nil
        }
    }
}

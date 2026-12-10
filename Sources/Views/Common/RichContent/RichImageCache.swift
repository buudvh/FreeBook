import UIKit

/// Bộ đệm + tải ảnh của `RichRemoteImage` / `RichImageViewer`.
final class RichImageCache: @unchecked Sendable {
    static let shared = RichImageCache()
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 120
    }

    func image(for url: String) -> UIImage? {
        cache.object(forKey: url as NSString)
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
            return image
        } catch {
            return nil
        }
    }
}

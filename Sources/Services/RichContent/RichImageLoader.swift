import Foundation
import ImageIO
import UIKit

/// Tải ảnh của bài diễn đàn / bài báo (ảnh khối, ảnh cỡ chữ, lưới ảnh, poster video, trình xem ảnh) **kèm header của bài**
/// (`headers` của `posts.js` / `article.js` — Referer, Cookie, User-Agent). Thay `RichImageCache` (giải mã nguyên cỡ bằng
/// `UIImage(data:)` trên luồng gọi) từ đợt tái cấu trúc ảnh / video diễn đàn (anh Bửu: "diễn đàn mở video, ảnh dễ vỡ giao
/// diện"), khuôn `ComicImageLoader` / `CoverImageLoader`:
///
/// - **Cỡ trước, ảnh sau**: tải dạng dòng byte, đọc thuộc tính `CGImageSource` của phần đầu tệp ⇒ biết cỡ điểm ảnh gốc khi
///   mới về vài KB, ghi `RichImageSizeStore` và báo `onSize` ngay (view chốt khung đúng cỡ trước khi ảnh về).
/// - **Giảm cỡ ngoài main**: ImageIO dựng ảnh thu nhỏ bề ngang ≤ `maxPixelWidth`, tổng ≤ `maxDecodedPixels`, cạnh dài ≤
///   `maxTextureSide`; không giải mã ảnh gốc nguyên cỡ. Bản "đủ cỡ" của trình xem ảnh (`fullPixelWidth`) chỉ chặn tổng
///   điểm ảnh ở `viewerMaxPixels` (~2,5 × màn).
/// - **`NSCache` theo dung lượng** (`totalCostLimit`), khoá = URL + bề ngang giảm cỡ. Bản đủ cỡ của trình xem ở **cache
///   riêng nhỏ** (`viewerCostLimit`) — dùng chung thì mở một ảnh lớn đẩy hết ảnh cột ra, đóng trình xem các hàng tải lại.
/// - **Gộp request trùng**: nhiều view cùng một URL ⇒ một lượt tải. Một người chờ bị huỷ (hàng cuộn khỏi màn) chỉ người đó
///   nhận `CancellationError`; lượt tải chỉ dừng khi người chờ cuối rời đi.
/// - **Trần số request** đồng thời (`maxConcurrentRequests`); lượt đang chờ chỗ mà bị huỷ thì không tải.
actor RichImageLoader {
    static let shared = RichImageLoader()

    static let maxConcurrentRequests = 4
    static let requestTimeout: TimeInterval = 30
    static let memoryCostLimit = 64 * 1024 * 1024
    static let viewerCostLimit = 40 * 1024 * 1024
    static let maxDecodedPixels: Double = 16_000_000
    /// Trần điểm ảnh của bản trình xem: ≈ 2,5 × màn iPhone lớn nhất (1320 × 2868 ≈ 3,8 MP) ⇒ ≤ ~38 MB sau giải mã — đủ
    /// nét khi phóng to, mà `TabView` giữ cả trang hai bên cũng chỉ 2–3 ảnh cỡ này.
    static let viewerMaxPixels: Double = 9_500_000
    static let maxTextureSide: Double = 8192

    /// Bề ngang giảm cỡ theo chỗ vẽ (px): ảnh khối / poster / ảnh cỡ chữ (cột rộng nhất 440 pt × 3 — ảnh cỡ chữ tải về mà
    /// to thì vẽ khối dưới đoạn bằng đúng bản này), ô lưới ảnh; trình xem ảnh lấy bản "đủ cỡ" (0 — chặn ở `viewerMaxPixels`).
    static let columnPixelWidth = 1320
    static let thumbnailPixelWidth = 600
    static let fullPixelWidth = 0

    /// `NSCache` bọc trong lớp `Sendable` để đọc đồng bộ từ main (view dựng) và từ hàm `nonisolated`.
    private final class MemoryCache: @unchecked Sendable {
        private let cache = NSCache<NSString, UIImage>()

        init(costLimit: Int) {
            cache.totalCostLimit = costLimit
        }

        func image(forKey key: String) -> UIImage? {
            cache.object(forKey: key as NSString)
        }

        func insert(_ image: UIImage, forKey key: String) {
            let cost = image.cgImage.map { $0.bytesPerRow * $0.height } ?? 1
            cache.setObject(image, forKey: key as NSString, cost: cost)
        }
    }

    /// Một lượt tải đang bay của một URL và những người đang chờ nó. `token` phân biệt lượt cũ đã bị huỷ với lượt mới cùng
    /// URL (lượt cũ về muộn không được trả kết quả cho người chờ lượt mới).
    private final class Flight {
        let token = UUID()
        var task: Task<Void, Never>?
        var waiters: [UUID: CheckedContinuation<Data, Error>] = [:]
        var sizeHandlers: [UUID: @MainActor @Sendable (CGSize) -> Void] = [:]
    }

    private struct SlotWaiter {
        let id: UUID
        let continuation: CheckedContinuation<Void, Error>
    }

    private let memoryCache = MemoryCache(costLimit: RichImageLoader.memoryCostLimit)
    private let viewerCache = MemoryCache(costLimit: RichImageLoader.viewerCostLimit)
    private var flights: [String: Flight] = [:]
    private var activeRequests = 0
    private var slotWaiters: [SlotWaiter] = []
    /// `host|lý do` đã log trong phiên — bài nhiều ảnh cùng một CDN chặn không làm ngập log.
    private var loggedFailures: Set<String> = []

    // MARK: - API

    /// Ảnh đã có trong bộ nhớ (không I/O) — view gọi lúc dựng để hàng dựng lại không nháy ô chờ.
    nonisolated func cachedImage(url: String, maxPixelWidth: Int) -> UIImage? {
        cache(for: maxPixelWidth).image(forKey: Self.memoryKey(url: url, maxPixelWidth: maxPixelWidth))
    }

    /// Ảnh đã giảm cỡ; `nil` khi URL hỏng, tải lỗi, không phải ảnh hoặc người gọi bị huỷ. `onSize` nhận cỡ điểm ảnh gốc
    /// ngay khi đọc được (có thể trước khi hàm trả về); cỡ đã biết từ trước thì không gọi.
    nonisolated func image(url: String, headers: [String: String], maxPixelWidth: Int,
                           onSize: (@MainActor @Sendable (CGSize) -> Void)? = nil) async -> UIImage? {
        let key = Self.memoryKey(url: url, maxPixelWidth: maxPixelWidth)
        let imageCache = cache(for: maxPixelWidth)
        if let cached = imageCache.image(forKey: key) { return cached }
        guard let data = try? await sharedData(url: url, headers: headers, onSize: onSize), !Task.isCancelled else {
            return nil
        }
        guard let image = Self.downsample(data, maxPixelWidth: maxPixelWidth) else {
            await logFailure(url: url, reason: "không giải mã được", detail: "\(data.count) byte")
            return nil
        }
        imageCache.insert(image, forKey: key)
        return image
    }

    /// Bản trình xem (`fullPixelWidth`) ở cache riêng; còn lại cache cột.
    private nonisolated func cache(for maxPixelWidth: Int) -> MemoryCache {
        maxPixelWidth <= 0 ? viewerCache : memoryCache
    }

    // MARK: - Gộp request

    /// Byte của ảnh `url` — vào lượt tải đang bay nếu có.
    private func sharedData(url: String, headers: [String: String],
                      onSize: (@MainActor @Sendable (CGSize) -> Void)?) async throws -> Data {
        try Task.checkCancellation()
        let id = UUID()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Data, Error>) in
                join(url: url, headers: headers, id: id, continuation: continuation, onSize: onSize)
            }
        } onCancel: {
            Task { await self.leave(url: url, id: id) }
        }
    }

    private func join(url: String, headers: [String: String], id: UUID,
                      continuation: CheckedContinuation<Data, Error>,
                      onSize: (@MainActor @Sendable (CGSize) -> Void)?) {
        let flight: Flight
        if let existing = flights[url] {
            flight = existing
        } else {
            flight = Flight()
            flights[url] = flight
            let token = flight.token
            flight.task = Task { [weak self] in
                guard let self else { return }
                do {
                    let data = try await self.download(url: url, headers: headers)
                    await self.finish(url: url, token: token, result: .success(data))
                } catch {
                    await self.finish(url: url, token: token, result: .failure(error))
                }
            }
        }
        flight.waiters[id] = continuation
        if let onSize { flight.sizeHandlers[id] = onSize }
    }

    /// Người chờ `id` rời đi (hàng bị huỷ): chỉ người đó nhận `CancellationError`; hết người chờ ⇒ huỷ lượt tải.
    private func leave(url: String, id: UUID) {
        guard let flight = flights[url], let continuation = flight.waiters.removeValue(forKey: id) else { return }
        flight.sizeHandlers[id] = nil
        continuation.resume(throwing: CancellationError())
        guard flight.waiters.isEmpty else { return }
        flight.task?.cancel()
        flights[url] = nil
    }

    private func finish(url: String, token: UUID, result: Result<Data, Error>) {
        guard let flight = flights[url], flight.token == token else { return }
        flights[url] = nil
        if case .success(let data) = result, RichImageSizeStore.shared.naturalSize(for: url) == nil,
           let size = Self.pixelSize(of: data, isFinal: true) {
            publish(size, for: url, to: flight)
        }
        for continuation in flight.waiters.values { continuation.resume(with: result) }
        flight.waiters.removeAll()
        flight.sizeHandlers.removeAll()
    }

    /// Ghi cỡ gốc vào kho rồi báo mọi người đang chờ lượt tải này.
    private func publish(_ size: CGSize, for url: String, to flight: Flight? = nil) {
        RichImageSizeStore.shared.record(size, for: url)
        guard let handlers = (flight ?? flights[url])?.sizeHandlers.values, !handlers.isEmpty else { return }
        let callbacks = Array(handlers)
        Task { @MainActor in
            for callback in callbacks { callback(size) }
        }
    }

    // MARK: - Mạng

    /// Tải cả tệp dạng dòng byte; đọc cỡ từ phần đầu (4 KB, 8 KB, 16 KB… — mỗi lần gấp đôi) tới khi ra.
    private nonisolated func download(url: String, headers: [String: String]) async throws -> Data {
        guard let target = URL(string: url), let scheme = target.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            throw Self.error("URL ảnh không hợp lệ")
        }
        var request = URLRequest(url: target, timeoutInterval: Self.requestTimeout)
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        try await acquireSlot()
        do {
            try Task.checkCancellation()
            let (bytes, response) = try await URLSession.shared.bytes(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw Self.error("HTTP \(http.statusCode)")
            }
            // Gom vào `[UInt8]` đặt sẵn dung lượng (`Data.append` từng byte chậm với ảnh vài MB); chỉ chép sang `Data` ở
            // các mốc dò cỡ (thường xong ở 4–16 KB) và một lần cuối.
            var buffer: [UInt8] = []
            buffer.reserveCapacity(response.expectedContentLength > 0
                ? Int(min(response.expectedContentLength, 32 * 1024 * 1024)) : 256 * 1024)
            var sizeKnown = RichImageSizeStore.shared.naturalSize(for: url) != nil
            var nextProbe = 4096
            for try await byte in bytes {
                buffer.append(byte)
                guard !sizeKnown, buffer.count >= nextProbe else { continue }
                nextProbe *= 2
                if let size = Self.pixelSize(of: Data(buffer), isFinal: false) {
                    sizeKnown = true
                    await publish(size, for: url)
                }
            }
            releaseSlotLater()
            return Data(buffer)
        } catch {
            releaseSlotLater()
            if !(error is CancellationError), (error as? URLError)?.code != .cancelled {
                await logFailure(url: url, reason: error.localizedDescription)
            }
            throw error
        }
    }

    private nonisolated func releaseSlotLater() {
        Task { await self.releaseSlot() }
    }

    /// Khoá gộp = host + lý do, **không kèm số liệu riêng từng ảnh** (`detail`, vd số byte): dòng `❌` ghi cả khi tắt log,
    /// mỗi ảnh SVG / hỏng của cùng host một dòng thì ngập log.
    private func logFailure(url: String, reason: String, detail: String? = nil) {
        let host = URL(string: url)?.host ?? "?"
        guard loggedFailures.insert("\(host)|\(reason)").inserted else { return }
        let suffix = detail.map { " (\($0))" } ?? ""
        AppLogger.shared.log("❌ [RichImage] Không tải được ảnh (\(host)): \(reason)\(suffix)")
    }

    // MARK: - Trần request

    private func acquireSlot() async throws {
        try Task.checkCancellation()
        if activeRequests < Self.maxConcurrentRequests {
            activeRequests += 1
            return
        }
        let id = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                slotWaiters.append(SlotWaiter(id: id, continuation: continuation))
            }
        } onCancel: {
            Task { await self.cancelSlotWaiter(id: id) }
        }
    }

    /// Trao chỗ thẳng cho người chờ đầu hàng (giữ nguyên `activeRequests`) hoặc trả chỗ.
    private func releaseSlot() {
        if slotWaiters.isEmpty {
            activeRequests = max(0, activeRequests - 1)
        } else {
            slotWaiters.removeFirst().continuation.resume()
        }
    }

    private func cancelSlotWaiter(id: UUID) {
        guard let index = slotWaiters.firstIndex(where: { $0.id == id }) else { return }
        slotWaiters.remove(at: index).continuation.resume(throwing: CancellationError())
    }

    // MARK: - Cỡ + giải mã

    private static func memoryKey(url: String, maxPixelWidth: Int) -> String {
        "\(url)|w\(max(maxPixelWidth, 0))"
    }

    /// Cỡ điểm ảnh gốc (đã tính hướng EXIF) đọc từ thuộc tính — không giải mã. `isFinal == false`: dữ liệu còn đang về.
    static func pixelSize(of data: Data, isFinal: Bool) -> CGSize? {
        let source = CGImageSourceCreateIncremental([kCGImageSourceShouldCache: false] as CFDictionary)
        CGImageSourceUpdateData(source, data as CFData, isFinal)
        return pixelSize(of: source)
    }

    private static func pixelSize(of source: CGImageSource) -> CGSize? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
              let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue,
              width > 0, height > 0 else { return nil }
        // EXIF hướng 5…8 xoay 90°: bề ngang hiển thị là chiều cao gốc.
        let orientation = (properties[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
        return orientation >= 5 ? CGSize(width: height, height: width) : CGSize(width: width, height: height)
    }

    /// Giảm cỡ bằng ImageIO (khuôn `ComicImageLoader.downsample`): bề ngang ≤ `maxPixelWidth` và tổng ≤ `maxDecodedPixels`;
    /// `maxPixelWidth` ≤ 0 (trình xem) ⇒ không chặn ngang, tổng ≤ `viewerMaxPixels`; cạnh dài ≤ `maxTextureSide`. Ảnh ra
    /// `scale` 1.
    static func downsample(_ data: Data, maxPixelWidth: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetCount(source) > 0 else { return nil }
        var options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true
        ]
        if let size = pixelSize(of: source) {
            let pixelBudget = maxPixelWidth > 0 ? maxDecodedPixels : viewerMaxPixels
            var scale = min(1, (pixelBudget / (size.width * size.height)).squareRoot())
            if maxPixelWidth > 0 { scale = min(scale, Double(maxPixelWidth) / size.width) }
            scale = min(scale, maxTextureSide / max(size.width, size.height))
            options[kCGImageSourceThumbnailMaxPixelSize] = max(1, Int((max(size.width, size.height) * scale).rounded(.up)))
        } else {
            options[kCGImageSourceThumbnailMaxPixelSize] = 4096
        }
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage, scale: 1, orientation: .up)
    }

    private static func error(_ message: String) -> NSError {
        NSError(domain: "RichImageLoader", code: -1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}

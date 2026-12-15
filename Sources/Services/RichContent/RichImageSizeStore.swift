import CoreGraphics
import Foundation

/// Cỡ đã biết của ảnh / video trong bài diễn đàn / bài báo, theo URL — **không bao giờ nhả** (khác bộ đệm ảnh): hàng của bài
/// dựng lại (cuộn đi rồi quay về, xoay màn) đọc lại đúng cỡ này ngay lúc dựng ⇒ khung không đổi cỡ.
///
/// - Cỡ tự nhiên (điểm ảnh gốc, chưa giảm cỡ) của ảnh: `RichImageLoader` ghi ngay khi đọc được đầu tệp ảnh (thuộc tính
///   `CGImageSource`, trước khi giải mã). Luật icon / ảnh to (1 px = 1 pt, cạnh ≤ 120 px là icon, ≥ 240 × 160 px là ảnh
///   thật cạnh chữ) đọc cỡ này — ảnh trong bộ đệm đã giảm cỡ nên không dùng cỡ của nó được.
/// - Tỉ lệ khung video đã **chốt** theo `src` (ghi một lần): khung dựng lại giữ đúng tỉ lệ lần đầu, kể cả khi poster tải
///   xong sau đó.
///
/// Đọc / ghi từ main (view dựng) và từ luồng nền (loader) ⇒ khoá.
final class RichImageSizeStore: @unchecked Sendable {
    static let shared = RichImageSizeStore()

    /// Trần số mục — quá thì xoá hết (mỗi mục vài chục byte, chỉ để chặn phiên đọc cực dài).
    private static let entryLimit = 20_000

    private let lock = NSLock()
    private var naturalSizes: [String: CGSize] = [:]
    private var videoAspects: [String: CGFloat] = [:]

    private init() {}

    /// Cỡ điểm ảnh gốc của ảnh `url`; `nil` = chưa đọc được.
    func naturalSize(for url: String) -> CGSize? {
        lock.withLock { naturalSizes[url] }
    }

    func record(_ size: CGSize, for url: String) {
        guard size.width > 0, size.height > 0 else { return }
        lock.withLock {
            if naturalSizes.count >= Self.entryLimit { naturalSizes.removeAll() }
            naturalSizes[url] = size
        }
    }

    /// Tỉ lệ (rộng / cao) khung video của `src`: đã chốt ⇒ tỉ lệ đó; chưa ⇒ chốt `proposed` rồi trả lại nó.
    func decideVideoAspect(src: String, proposed: CGFloat) -> CGFloat {
        lock.withLock {
            if let decided = videoAspects[src] { return decided }
            if videoAspects.count >= Self.entryLimit { videoAspects.removeAll() }
            videoAspects[src] = proposed
            return proposed
        }
    }
}

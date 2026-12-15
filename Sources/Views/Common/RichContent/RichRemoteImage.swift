import SwiftUI
import UIKit

/// Ảnh trong bài báo / bài diễn đàn: tải qua `RichImageLoader` **kèm header của bài** (Referer, Cookie, User-Agent của
/// `posts.js` / `article.js`), vẽ trong **khung cỡ cố định** `RichMediaFrame` (đợt tái cấu trúc ảnh / video — anh Bửu:
/// "diễn đàn mở video, ảnh dễ vỡ giao diện").
///
/// - Cỡ khung chốt lúc dựng: cỡ khai trong HTML (`declaredSize`) → cỡ gốc đã biết theo URL (`RichImageSizeStore`, không nhả)
///   → chưa biết ⇒ ô chờ cao `placeholderHeight`, đổi **một lần** khi `RichImageLoader` đọc được cỡ từ đầu tệp ảnh (trước khi
///   ảnh về / giải mã). Ảnh về sau đó vẽ `.fit` trong khung đã chốt — không đổi cỡ khung. Lần đổi một lần đó ghi
///   `RichScrollJitterLog` (số ảnh "về sau ô chờ").
/// - `limitsToNaturalSize` (ảnh khối, 1.3.1279 — anh Bửu: "app chưa phân biệt được giữa hình ảnh và icon ảnh"): không phóng
///   quá cỡ thật (1 px của trang = 1 pt, như trình duyệt); cạnh dài ≤ `iconMaxSide` px ⇒ icon: đứng đầu dòng, không bo góc;
///   ảnh nhỏ hơn cột canh giữa. Cỡ dùng cho luật này là cỡ **gốc** (ảnh trong bộ nhớ đã giảm cỡ).
/// - Ảnh giảm cỡ theo `maxPixelWidth` (mặc định bề ngang cột) ngoài main; bìa bài, thẻ nhúng dùng kiểu đủ khung cột.
struct RichRemoteImage: View {
    let url: String
    let headers: [String: String]
    let placeholderHeight: CGFloat
    let cornerRadius: CGFloat
    let limitsToNaturalSize: Bool
    let maxPixelWidth: Int

    /// Cạnh dài tối đa (px) của icon — cùng ngưỡng cỡ khai của ảnh cỡ chữ (`RichContentParser.isInlineImage`).
    static let iconMaxSide: CGFloat = 120

    @State private var image: UIImage?
    /// Cỡ dùng để chốt khung (khai trong HTML hoặc cỡ gốc); `nil` = đang ở ô chờ.
    @State private var frameSize: CGSize?
    @State private var failed = false

    /// Mọi thứ đã biết được đọc ngay lúc dựng (ảnh trong bộ nhớ, cỡ khai, cỡ gốc đã biết) ⇒ hàng `LazyVStack` dựng lại mở
    /// đúng cỡ từ khung đầu (bài học 1.3.1282 / 1.3.1296).
    init(url: String, headers: [String: String], declaredSize: CGSize? = nil, placeholderHeight: CGFloat = 180,
         cornerRadius: CGFloat = 8, limitsToNaturalSize: Bool = false,
         maxPixelWidth: Int = RichImageLoader.columnPixelWidth) {
        self.url = url
        self.headers = headers
        self.placeholderHeight = placeholderHeight
        self.cornerRadius = cornerRadius
        self.limitsToNaturalSize = limitsToNaturalSize
        self.maxPixelWidth = maxPixelWidth
        let cached = RichImageLoader.shared.cachedImage(url: url, maxPixelWidth: maxPixelWidth)
        _image = State(initialValue: cached)
        // Ảnh đã trong bộ nhớ mà kho cỡ chưa có (cỡ không đọc được từ đầu tệp) ⇒ lấy tỉ lệ của chính ảnh, không mở ô chờ.
        _frameSize = State(initialValue: Self.usable(declaredSize) ?? RichImageSizeStore.shared.naturalSize(for: url)
            ?? cached.map(Self.pixelSize(of:)))
    }

    var body: some View {
        Group {
            if let frameSize {
                framed(pixelSize: frameSize)
            } else {
                placeholderFill
                    .frame(maxWidth: .infinity)
                    .frame(height: placeholderHeight)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            }
        }
        .task(id: url) { await load() }
    }

    @ViewBuilder
    private var placeholderFill: some View {
        if let image {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        } else {
            Color(UIColor.secondarySystemBackground)
                .overlay {
                    if failed {
                        Image(systemName: "photo")
                            .foregroundColor(.secondary)
                    } else {
                        ProgressView()
                    }
                }
        }
    }

    /// Khung theo tỉ lệ `pixelSize`; `limitsToNaturalSize` ⇒ không quá cỡ thật, icon đứng đầu dòng không bo góc.
    private func framed(pixelSize: CGSize) -> some View {
        let width = max(pixelSize.width, 1)
        let height = max(pixelSize.height, 1)
        let isIcon = limitsToNaturalSize && max(width, height) <= Self.iconMaxSide
        return RichMediaFrame(
            aspectRatio: width / height,
            maxWidth: limitsToNaturalSize ? width : nil,
            alignment: isIcon ? .leading : .center,
            cornerRadius: isIcon ? 0 : cornerRadius
        ) {
            placeholderFill
        }
    }

    @MainActor
    private func load() async {
        guard image == nil else {
            if frameSize == nil {
                frameSize = RichImageSizeStore.shared.naturalSize(for: url) ?? image.map(Self.pixelSize(of:))
            }
            return
        }
        let hadFrame = frameSize != nil
        let loaded = await RichImageLoader.shared.image(url: url, headers: headers, maxPixelWidth: maxPixelWidth) { size in
            guard frameSize == nil else { return }
            frameSize = size
        }
        guard !Task.isCancelled else { return }
        if frameSize == nil { frameSize = RichImageSizeStore.shared.naturalSize(for: url) ?? loaded.map(Self.pixelSize(of:)) }
        if !hadFrame, frameSize != nil { RichScrollJitterLog.shared.noteImageResizedPlaceholder() }
        if let loaded { image = loaded } else { failed = true }
    }

    /// Cỡ khai dùng được (cả hai chiều dương).
    private static func usable(_ size: CGSize?) -> CGSize? {
        guard let size, size.width > 0, size.height > 0 else { return nil }
        return size
    }

    /// Cỡ điểm ảnh của ảnh đã giảm cỡ — chỉ dự phòng khi không đọc được cỡ gốc.
    static func pixelSize(of image: UIImage) -> CGSize {
        CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
    }
}

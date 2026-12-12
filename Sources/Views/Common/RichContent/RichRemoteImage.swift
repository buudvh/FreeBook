import SwiftUI
import UIKit

/// Ảnh trong bài báo / bài diễn đàn: tải bằng `URLSession` **kèm header** của bài (`headers` của `article.js` / `posts.js`
/// — Referer, Cookie, User-Agent; hợp đồng vbook) rồi vẽ theo **đúng tỉ lệ ảnh** (khác `RemoteCoverImage` vốn cần khung
/// cha cho sẵn). Lúc chờ: ô giữ chỗ cao `placeholderHeight`. Bộ nhớ đệm RAM dùng chung (`NSCache`).
///
/// `limitsToNaturalSize` (ảnh khối của bài, 1.3.1279 — anh Bửu: "app chưa phân biệt được giữa hình ảnh và icon ảnh"): không
/// phóng ảnh to hơn cỡ thật (1 px của trang = 1 pt, như trình duyệt) — icon đứng riêng một khối trước bị kéo to cả bề ngang.
/// Icon (cạnh dài ≤ `iconMaxSide` px) đứng đầu dòng, không bo góc; ảnh nhỏ hơn khung canh giữa; ảnh to vẫn đủ bề ngang.
/// Bìa bài, thẻ nhúng, trình xem ảnh giữ kiểu kéo đủ khung.
///
/// Ảnh đã từng tải mà bộ nhớ đệm đã nhả (1.3.1296): ô chờ dựng **đúng cỡ ảnh** (`RichImageCache.pixelSize(for:)`, cùng
/// bố cục với ảnh thật — `sized`) ⇒ hàng dựng lại không nhảy. Ảnh về sau ô chờ 180pt ⇒ báo `RichScrollJitterLog`.
struct RichRemoteImage: View {
    let url: String
    let headers: [String: String]
    let placeholderHeight: CGFloat
    let cornerRadius: CGFloat
    let limitsToNaturalSize: Bool

    /// Cạnh dài tối đa (px) của icon — cùng ngưỡng cỡ khai của ảnh cỡ chữ (`RichContentParser.isInlineImage`).
    static let iconMaxSide: CGFloat = 120

    @State private var image: UIImage?
    /// Cỡ điểm ảnh đã biết khi ảnh chưa (hoặc không còn) trong bộ nhớ đệm — ô chờ vẽ đúng cỡ này.
    @State private var knownSize: CGSize?
    @State private var failed = false

    /// Ảnh đã có trong bộ nhớ đệm ⇒ dựng ngay đúng cỡ (1.3.1282): `LazyVStack` của bài gỡ rồi dựng lại hàng khi cuộn, trước
    /// đây hàng mở bằng ô chờ 180pt rồi mới co / giãn theo ảnh ⇒ bài giật lúc cuộn lên.
    init(url: String, headers: [String: String], placeholderHeight: CGFloat = 180, cornerRadius: CGFloat = 8,
         limitsToNaturalSize: Bool = false) {
        self.url = url
        self.headers = headers
        self.placeholderHeight = placeholderHeight
        self.cornerRadius = cornerRadius
        self.limitsToNaturalSize = limitsToNaturalSize
        let cached = RichImageCache.shared.image(for: url)
        _image = State(initialValue: cached)
        _knownSize = State(initialValue: cached == nil ? RichImageCache.shared.pixelSize(for: url) : nil)
    }

    var body: some View {
        Group {
            if let image {
                sized(Image(uiImage: image).resizable(), pixelSize: RichImageCache.pixelSize(of: image))
            } else if let knownSize {
                sized(placeholderFill, pixelSize: knownSize)
            } else {
                placeholderFill
                    .frame(maxWidth: .infinity)
                    .frame(height: placeholderHeight)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            }
        }
        .task(id: url) { await load() }
    }

    private var placeholderFill: some View {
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

    /// Bố cục chung của ảnh và ô chờ đúng cỡ: theo tỉ lệ ảnh; `limitsToNaturalSize` ⇒ không quá cỡ thật (1 px = 1 pt), icon
    /// đứng đầu dòng không bo góc, ảnh nhỏ hơn khung canh giữa.
    @ViewBuilder
    private func sized<Content: View>(_ content: Content, pixelSize: CGSize) -> some View {
        let width = max(pixelSize.width, 1)
        let ratio = CGSize(width: width, height: max(pixelSize.height, 1))
        if limitsToNaturalSize {
            let isIcon = max(width, pixelSize.height) <= Self.iconMaxSide
            content
                .aspectRatio(ratio, contentMode: .fit)
                .frame(maxWidth: width)
                .clipShape(RoundedRectangle(cornerRadius: isIcon ? 0 : cornerRadius))
                .frame(maxWidth: .infinity, alignment: isIcon ? .leading : .center)
        } else {
            content
                .aspectRatio(ratio, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        }
    }

    @MainActor
    private func load() async {
        if let cached = RichImageCache.shared.image(for: url) {
            if image !== cached { image = cached }
            return
        }
        let hadKnownSize = knownSize != nil
        guard let loaded = await RichImageCache.shared.load(url: url, headers: headers) else {
            failed = true
            return
        }
        image = loaded
        if !hadKnownSize { RichScrollJitterLog.shared.noteImageResizedPlaceholder() }
    }
}

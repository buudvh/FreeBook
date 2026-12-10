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
struct RichRemoteImage: View {
    let url: String
    let headers: [String: String]
    let placeholderHeight: CGFloat
    let cornerRadius: CGFloat
    let limitsToNaturalSize: Bool

    /// Cạnh dài tối đa (px) của icon — cùng ngưỡng cỡ khai của ảnh cỡ chữ (`RichContentParser.isInlineImage`).
    static let iconMaxSide: CGFloat = 120

    @State private var image: UIImage?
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
        _image = State(initialValue: RichImageCache.shared.image(for: url))
    }

    var body: some View {
        Group {
            if let image {
                if limitsToNaturalSize {
                    naturalSizeImage(image)
                } else {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                }
            } else {
                Color(UIColor.secondarySystemBackground)
                    .frame(maxWidth: .infinity)
                    .frame(height: placeholderHeight)
                    .overlay {
                        if failed {
                            Image(systemName: "photo")
                                .foregroundColor(.secondary)
                        } else {
                            ProgressView()
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            }
        }
        .task(id: url) { await load() }
    }

    /// Cỡ thật = điểm ảnh × `scale` (ảnh tải bằng `UIImage(data:)` có `scale` 1 ⇒ 1 px = 1 pt).
    private func naturalSizeImage(_ image: UIImage) -> some View {
        let width = max(image.size.width * image.scale, 1)
        let height = image.size.height * image.scale
        let isIcon = max(width, height) <= Self.iconMaxSide
        return Image(uiImage: image)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(maxWidth: width)
            .clipShape(RoundedRectangle(cornerRadius: isIcon ? 0 : cornerRadius))
            .frame(maxWidth: .infinity, alignment: isIcon ? .leading : .center)
    }

    @MainActor
    private func load() async {
        if let cached = RichImageCache.shared.image(for: url) {
            if image !== cached { image = cached }
            return
        }
        guard let loaded = await RichImageCache.shared.load(url: url, headers: headers) else {
            failed = true
            return
        }
        image = loaded
    }
}

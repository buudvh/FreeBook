import SwiftUI
import UIKit

/// Ảnh trong bài báo / bài diễn đàn: tải bằng `URLSession` **kèm header** của bài (`headers` của `article.js` / `posts.js`
/// — Referer, Cookie, User-Agent; hợp đồng vbook) rồi vẽ theo **đúng tỉ lệ ảnh** (khác `RemoteCoverImage` vốn cần khung
/// cha cho sẵn). Lúc chờ: ô giữ chỗ cao `placeholderHeight`. Bộ nhớ đệm RAM dùng chung (`NSCache`).
struct RichRemoteImage: View {
    let url: String
    let headers: [String: String]
    var placeholderHeight: CGFloat = 180
    var cornerRadius: CGFloat = 8

    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: .infinity)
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
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .task(id: url) { await load() }
    }

    @MainActor
    private func load() async {
        if let cached = RichImageCache.shared.image(for: url) {
            image = cached
            return
        }
        guard let loaded = await RichImageCache.shared.load(url: url, headers: headers) else {
            failed = true
            return
        }
        image = loaded
    }
}

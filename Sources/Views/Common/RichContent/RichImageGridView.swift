import SwiftUI
import UIKit

/// Lưới ảnh vuông của `RichBlock.gallery` (1.3.1275 — bài Weibo nhiều ảnh xếp ảnh trong `<table>`, trước bị bỏ mất): 2 cột với
/// 2 / 4 ảnh, còn lại 3 cột (như lưới của Weibo); ảnh lấp đầy ô (cắt mép), chạm ⇒ trình xem ảnh đủ khung. Tải kèm header của
/// bài qua `RichImageCache` như `RichRemoteImage`.
struct RichImageGridView: View {
    let urls: [String]
    let headers: [String: String]
    let onOpenImage: (String) -> Void

    var body: some View {
        let columns = urls.count == 2 || urls.count == 4 ? 2 : 3
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: columns), spacing: 4) {
            ForEach(Array(urls.enumerated()), id: \.offset) { _, url in
                Button { onOpenImage(url) } label: {
                    Color(UIColor.secondarySystemBackground)
                        .aspectRatio(1, contentMode: .fit)
                        .overlay { Thumbnail(url: url, headers: headers) }
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// Ảnh lấp đầy một ô vuông.
    private struct Thumbnail: View {
        let url: String
        let headers: [String: String]

        @State private var image: UIImage?
        @State private var failed = false

        var body: some View {
            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else if failed {
                    Image(systemName: "photo")
                        .foregroundColor(.secondary)
                } else {
                    ProgressView()
                }
            }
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
}

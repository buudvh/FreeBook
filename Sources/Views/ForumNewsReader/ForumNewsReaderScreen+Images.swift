import Foundation

/// Chạm ảnh trong bài ⇒ trình xem ảnh vuốt ngang (`RichImageViewer`) với mọi ảnh của chủ đề / bài báo (kế hoạch
/// 2026-12-15 mục 21, anh Bửu).
extension ForumNewsReaderScreen {
    /// Chủ đề: ảnh khối của các bài **đang hiện** (chỉ xem chủ thớt thì chỉ bài chủ thớt), theo thứ tự, mỗi ảnh kèm header
    /// của bài; bài báo: ảnh bìa rồi ảnh trong nội dung.
    func openImage(_ url: String, _ headers: [String: String]) {
        if let thread {
            imageTarget = RichImageGallery.around(
                url: url, headers: headers,
                sources: thread.visibleItems.map { (blocks: $0.blocks, headers: $0.post.headers) }
            )
        } else if let news, let article = news.article {
            let cover = article.cover.isEmpty ? [] : [RichImageGallery.Entry(url: article.cover, headers: article.headers)]
            imageTarget = RichImageGallery.around(url: url, headers: headers,
                                                  sources: [(blocks: news.blocks, headers: article.headers)],
                                                  leading: cover)
        } else {
            imageTarget = RichImageGallery.around(url: url, headers: headers, sources: [])
        }
    }
}

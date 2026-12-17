import SwiftUI

/// Nút "Tải xuống N tập" ở đáy sheet "Tất cả tập" của màn xem (1.3.1366 — khuôn nút đáy mục lục Reader
/// `ReaderChapterDownloadBar`): N = tập chưa có bản tải trọn vẹn (`VideoOfflineLibrary`, đọc trong `body` ⇒ tải xong / xoá
/// là số đổi); tải hết ⇒ "Đã tải hết M tập", mờ. Bấm ⇒ nơi gọi mở sheet tải nhiều tập (`TaskOptionsSheet`) của phim; đang
/// tạo `Book` cho phim chưa lưu ⇒ vòng xoay.
struct VideoEpisodeDownloadBar: View {
    let bookId: String
    let episodes: [VideoPlaybackSession.Episode]
    let isPreparing: Bool
    let onDownload: () -> Void

    var body: some View {
        let playable = episodes.filter { !$0.isSection }
        let downloaded = VideoOfflineLibrary.shared.summary(bookId: bookId).completedEpisodes
        let remaining = playable.reduce(0) { downloaded.contains($1.index) ? $0 : $0 + 1 }
        Button(action: onDownload) {
            HStack(spacing: 8) {
                if isPreparing {
                    ProgressView().tint(.white)
                }
                Text(remaining == 0 ? "Đã tải hết \(playable.count) tập" : "Tải xuống \(remaining) tập")
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(.appFilled)
        .disabled(remaining == 0 || isPreparing)
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }
}

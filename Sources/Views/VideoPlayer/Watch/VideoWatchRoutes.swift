import Foundation
import Observation

/// Cờ mọi sheet mở từ phần dưới khung phim của màn xem. `VideoPlayerScreen` giữ (và trình bày qua `VideoWatchSheetsModifier`)
/// chứ không phải các view con: xoay ngang / toàn màn thì cả phần dưới bị gỡ (`VideoMinimizeDragContainer`), tự sang phim đề
/// xuất thì dải tập bị gỡ (`episodes` về rỗng) ⇒ sheet gắn trong đó tự đóng theo.
@MainActor
@Observable
final class VideoWatchRoutes {
    /// Các sheet loại trừ nhau, dùng chung một `.sheet(item:)`.
    enum Sheet: Identifiable {
        case allEpisodes
        case download(Book)
        case changeSource
        case share(URL)
        case comments(CategoryResult)

        var id: String {
            switch self {
            case .allEpisodes: return "allEpisodes"
            case .download(let book): return "download|\(book.bookId)"
            case .changeSource: return "changeSource"
            case .share(let url): return "share|\(url.absoluteString)"
            case .comments(let category): return "comments|\(category.id)"
            }
        }
    }

    var sheet: Sheet?
    /// Sheet con của sheet "Tất cả tập" — giữ ngoài cây của sheet đó (1.3.1370, 1.3.1374).
    var episodeChildSheet: VideoWatchEpisodeSheet.ChildSheet?
    var showsInfo = false
    /// Thể loại bấm trong sheet Thông tin — mở trang sau khi sheet đã đóng.
    var pendingGenre: CategoryResult?
    var playlistRequest: PlaylistAddRequest?
    var showsCollectionPicker = false
    var collectionPickerBookId = ""
    /// Đổi nguồn xong ⇒ sheet đóng hẳn rồi mới đóng màn (đóng màn lúc sheet còn hiện chỉ đóng được sheet).
    var didChangeSource = false

    private var isPresenting: Bool {
        sheet != nil || showsInfo || showsCollectionPicker || playlistRequest != nil
    }

    /// Mở một sheet. Đang có sheet khác (việc chờ mạng xong muộn, người dùng đã mở sheet khác) ⇒ bỏ qua, không đè lên.
    func open(_ sheet: Sheet) {
        guard !isPresenting else {
            AppLogger.shared.log("🎬 [VideoWatch] Bỏ mở sheet \(sheet.id): đang có sheet khác")
            return
        }
        self.sheet = sheet
    }

    func openInfo() {
        guard !isPresenting else { return }
        showsInfo = true
    }

    func openCollectionPicker(bookId: String) {
        guard !isPresenting else { return }
        collectionPickerBookId = bookId
        showsCollectionPicker = true
    }

    /// Chỉ khi sheet "Tất cả tập" còn mở.
    func openEpisodeChild(_ child: VideoWatchEpisodeSheet.ChildSheet) {
        guard case .allEpisodes? = sheet else { return }
        episodeChildSheet = child
    }
}

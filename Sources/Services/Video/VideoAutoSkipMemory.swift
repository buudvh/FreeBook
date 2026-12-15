import Foundation

/// Trí nhớ của "Tự bỏ qua mở đầu / kết thúc" (`VideoPlaybackSession+AutoSkip`): mỗi đoạn `timeSkip` chỉ được tự bỏ **một lần
/// mỗi tập** — kể cả khi người dùng bấm "Xem lại" (đoạn đã đánh dấu nên không tự bỏ lại).
///
/// Gắn với lượt mở phim (`openGeneration` — tăng ở mỗi lần mở và ở `stop()`) + chỉ số tập: đổi tập, đóng rồi mở lại ⇒ làm
/// mới. Nạp lại **cùng** tập (đổi server, thử lại, bản tải ↔ trực tuyến, phương án dự phòng mất tiếng — đều qua
/// `prepareForNewLoad`) thì giữ nguyên, nên không tự bỏ lại đoạn vừa xem lại.
struct VideoAutoSkipMemory {
    private var openGeneration = -1
    private var episodeIndex = -1
    private var handled: Set<VideoTimeSkip> = []

    /// `true` nếu đoạn chưa được xử lý trong tập này — đồng thời đánh dấu luôn (đánh dấu **trước** khi tua để tick đến muộn
    /// không bỏ hai lần).
    mutating func claim(_ skip: VideoTimeSkip, openGeneration: Int, episodeIndex: Int) -> Bool {
        if self.openGeneration != openGeneration || self.episodeIndex != episodeIndex {
            self.openGeneration = openGeneration
            self.episodeIndex = episodeIndex
            handled = []
        }
        return handled.insert(skip).inserted
    }
}

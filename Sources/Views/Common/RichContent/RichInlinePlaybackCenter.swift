import Foundation
import Observation

/// Video đang phát tại chỗ trong bài báo / bài diễn đàn (1.3.1275): mỗi lúc **một** video — ô video bấm ▶ thì ghi id của nó,
/// ô khác thấy id đổi thì dừng và trả về poster (`RichInlineVideoView`). Chỉ là trạng thái giao diện, không giữ player.
@MainActor
@Observable
final class RichInlinePlaybackCenter {
    static let shared = RichInlinePlaybackCenter()

    private(set) var activeID: UUID?

    private init() {}

    func activate(_ id: UUID) {
        activeID = id
    }
}

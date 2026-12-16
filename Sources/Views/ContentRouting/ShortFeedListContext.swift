import SwiftUI

/// Ngữ cảnh danh sách cho feed video ngắn dọc (reels): màn danh sách / tìm kiếm đặt qua `.shortFeedListContext(_:)`, để
/// `ContentDetailLink` chạm item `type: "short"` mở feed với **cả hàng chờ** (mọi item `short` đang hiện + nguồn nối trang),
/// không chỉ một video.
///
/// `makeLaunch` gọi lúc chạm (đọc danh sách mới nhất của màn), dựng bằng `ShortFeedLaunch.list(…)`; trả `nil` ⇒ router mở
/// feed một video như khi không có ngữ cảnh (`ContentDetailRouter.openIfVideo`).
struct ShortFeedListContext {
    let makeLaunch: @MainActor (ExtensionItemResult) -> ShortFeedLaunch?

    /// Khoá environment lồng trong type (một type chính mỗi file — khuôn `SheetPageBackEnvironment`).
    struct Key: EnvironmentKey {
        static var defaultValue: ShortFeedListContext? { nil }
    }
}

extension EnvironmentValues {
    var shortFeedListContext: ShortFeedListContext? {
        get { self[ShortFeedListContext.Key.self] }
        set { self[ShortFeedListContext.Key.self] = newValue }
    }
}

extension View {
    /// Gắn ở màn danh sách chứa các `ContentDetailLink` (vd kết quả tìm một nguồn).
    func shortFeedListContext(_ context: ShortFeedListContext?) -> some View {
        environment(\.shortFeedListContext, context)
    }
}

import SwiftUI

/// Nhánh `.video` của router `BookContentDestination` (Kệ, Lịch sử, Bộ sưu tập, Tìm trên kệ, mở lại lúc khởi động, chạm
/// tập ở Chi tiết): **cùng màn xem** với item danh sách (`VideoPlayerScreen(watch:)`), nằm trong `fullScreenCover` sẵn có
/// của chỗ gọi — đóng bằng `dismiss` của cover.
///
/// Model dựng **một lần** lúc màn hiện (cần `modelContainer` của environment, `init` không có) từ
/// `VideoWatchRequest(launch:)`: id của launch là id `Book` thật nên dùng nguyên; tập / giây của launch là tập muốn mở.
/// Tự phát theo công tắc như mọi lối vào; lượt mở lại lúc khởi động vẫn dừng sẵn (`ReaderSessionRestoreStore`).
/// Phim hoá ra là phim ngắn nhiều tập ⇒ vỏ `VideoWatchHandoffHost` chuyển sang feed dọc ngay trong cover này.
struct VideoWatchRouteView: View {
    let launch: BookContentLaunch

    @Environment(\.modelContext) private var modelContext
    @State private var model: VideoWatchModel? = nil

    var body: some View {
        ZStack {
            // Màn tự vẽ nền đen (nhạt dần khi thu nhỏ để lộ màn phía sau) ⇒ ở đây chỉ phủ đen trước khi model có.
            Color.black.opacity(model == nil ? 1 : 0).ignoresSafeArea()
            if let model {
                VideoWatchHandoffHost(model: model)
            }
        }
        .presentationBackground(.clear)
        .onAppear {
            guard model == nil else { return }
            model = VideoWatchModel(request: VideoWatchRequest(launch: launch), modelContainer: modelContext.container)
        }
    }
}

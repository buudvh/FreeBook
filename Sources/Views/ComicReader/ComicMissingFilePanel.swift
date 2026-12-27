import SwiftUI

/// Màn đọc tranh khi truyện nhập từ máy không còn ảnh trên máy: tải từ Drive hoặc chọn lại file, xong thì đọc tiếp đúng chỗ.
struct ComicMissingFilePanel: View {
    let launch: BookContentLaunch
    let onInstalled: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "book")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.7))
            Text("Thiếu file truyện")
                .font(.headline)
                .foregroundStyle(.white)
            Text("Truyện này chưa có trên máy đang dùng. Lấy lại file thì vẫn giữ tên, bìa và chỗ đang đọc dở.")
                .font(.footnote)
                .foregroundStyle(Color.white.opacity(0.7))
                .multilineTextAlignment(.center)
            MissingMediaButtons(bookId: launch.bookId, title: launch.bookTitle ?? "Truyện tranh", kind: .comic)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onReceive(MediaBackupCoordinator.shared.installed) { bookId in
            if bookId == launch.bookId { onInstalled() }
        }
    }
}

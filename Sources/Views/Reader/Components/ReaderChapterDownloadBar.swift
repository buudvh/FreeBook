import SwiftUI

/// Nút "Tải xuống N chương" ở đáy mục lục Reader (1.3.1364): N = chương chưa có bản trên máy; tải hết ⇒ "Đã tải hết M
/// chương", mờ. View riêng đọc `store.downloadedIndices` ⇒ mỗi chương tải xong chỉ nút này vẽ lại, không phải cả mục lục.
struct ReaderChapterDownloadBar: View {
    let store: ReaderChapterListStore
    let onDownload: () -> Void

    var body: some View {
        let total = store.totalCount
        let remaining = store.downloadedIndices.map { max(total - $0.count, 0) }
        Button(action: onDownload) {
            Text(title(total: total, remaining: remaining))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .buttonStyle(.appFilled)
        .disabled(remaining == 0)
        .task(id: total) { await store.refreshDownloadedIndices() }
    }

    private func title(total: Int, remaining: Int?) -> String {
        guard let remaining else { return "Tải xuống" }
        if remaining == 0 { return "Đã tải hết \(total) chương" }
        return "Tải xuống \(remaining) chương"
    }
}

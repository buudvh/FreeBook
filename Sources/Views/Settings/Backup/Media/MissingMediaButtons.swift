import SwiftData
import SwiftUI

/// Cặp nút "Tải từ Drive" / "Chọn lại file" cho phim, truyện tranh thiếu file trên máy (trang phim, màn đọc tranh). Đang tải thì
/// nút trái hiện phần trăm, bấm để dừng.
struct MissingMediaButtons: View {
    let bookId: String
    let title: String
    let kind: ExtensionContentKind
    /// Tập muốn lấy; `nil` = mọi tập thiếu.
    var episodeIndex: Int?

    @Environment(\.modelContext) private var modelContext
    @ObservedObject private var coordinator = MediaBackupCoordinator.shared
    @State private var reattachRequest: LocalMediaReattacher.Request?
    @State private var passwordMode: MediaBackupPasswordSheet.Mode?
    @State private var isPreparing = false

    private var entry: MediaBackupEntry? { coordinator.entry(bookId: bookId) }

    private var active: MediaBackupCoordinator.ActiveTransfer? {
        coordinator.active.flatMap { $0.entryId == entry?.id ? $0 : nil }
    }

    var body: some View {
        HStack(spacing: 10) {
            Button(action: downloadTapped) {
                Label(downloadTitle, systemImage: active == nil ? "icloud.and.arrow.down" : "stop.fill")
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .buttonStyle(.appFilled)
            .disabled(isPreparing)
            Button {
                reattachRequest = entry?.reattachRequest(episodeIndex: episodeIndex)
                    ?? LocalMediaReattacher.Request(bookId: bookId, title: title, kind: kind, episodeIndex: episodeIndex)
            } label: {
                Label("Chọn lại file", systemImage: "folder")
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .buttonStyle(.appFilled(Color(white: 0.24)))
            .disabled(active != nil)
        }
        .localMediaReattach($reattachRequest)
        .glassPremeasuredSheet(item: $passwordMode, key: "Mật khẩu phim nhạc") { mode in
            MediaBackupPasswordSheet(mode: mode, onDone: download)
        }
        .task(id: bookId) { await coordinator.rescan(container: modelContext.container) }
    }

    private var downloadTitle: String {
        if let active { return "Dừng · \(Int(active.fraction * 100))%" }
        return isPreparing ? "Đang đọc Drive…" : "Tải từ Drive"
    }

    private func downloadTapped() {
        if active != nil {
            coordinator.cancelTransfers()
            return
        }
        isPreparing = true
        Task {
            let error = await coordinator.refresh(container: modelContext.container)
            isPreparing = false
            if let error {
                ToastManager.shared.show(message: "Không đọc được Drive: \(error.localizedDescription)", type: .error)
                return
            }
            switch coordinator.gate {
            case .ready: download()
            case .needsPassword: passwordMode = .unlock
            case .needsNewPassword: ToastManager.shared.show(message: "Phim này chưa từng được tải lên Drive", type: .error)
            default: ToastManager.shared.show(message: "Hãy đăng nhập Google Drive ở Cài đặt, Sao lưu & khôi phục", type: .error)
            }
        }
    }

    private func download() {
        guard let entry, entry.downloadableParts.contains(where: { episodeIndex == nil || $0.metadata.part == episodeIndex }) else {
            ToastManager.shared.show(message: "Drive không có file này, hãy chọn lại file", type: .error)
            return
        }
        coordinator.downloadMissing(entryId: entry.id, part: episodeIndex, container: modelContext.container)
    }
}

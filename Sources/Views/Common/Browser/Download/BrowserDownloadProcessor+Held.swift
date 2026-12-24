import Foundation

/// File tải xong lúc trình duyệt đã đóng, chờ ở mục "Cần xem" của sheet hub (`FloatingHubDownloadNoticeRows`): bấm nút của ô
/// ⇒ làm thẳng, vì chính ô đã là câu hỏi (ghi rõ tên và việc thay bản đang có).
extension BrowserDownloadProcessor {
    /// Chuyển file sang chờ ở hub: bỏ khỏi "Đang chạy", báo toast (chạm ⇒ mở sheet hub). `announces: false` khi vừa có toast
    /// nói lý do (nhập Kệ lỗi, sao lưu bận…) — toast mới sẽ đè mất toast đó.
    func hold(
        id: UUID,
        fileURL: URL,
        fileName: String,
        kind: BrowserDownloadHeldStore.File.Kind,
        announces: Bool = true
    ) {
        session.markDone(id: id)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            AppLogger.shared.log("❌ [BrowserDownload] File .\(fileURL.pathExtension.lowercased()) mất trước khi chờ ở hub")
            ToastManager.shared.show(message: "Không còn thấy file \(fileName), hãy tải lại.", type: .error)
            return
        }
        AppLogger.shared.log("📌 [BrowserDownload] File .\(fileURL.pathExtension.lowercased()) chờ ở mục Cần xem của hub")
        held.add(id: id, fileURL: fileURL, fileName: fileName, kind: kind)
        guard announces else { return }
        ToastManager.shared.show(message: "Đã tải xong \(fileName), mở hub để xử lý", type: .info) {
            FloatingHubWindowManager.shared.openMainPage()
        }
    }

    /// Nút Cài / Nhập / Thêm của ô. Loại `share` đi qua `shareHeldFile` (phải đóng sheet hub trước).
    func performHeldFile(id: UUID) {
        guard let file = held.file(id: id), !file.isProcessing else { return }
        held.setProcessing(true, id: id)
        Task { @MainActor in
            var isHandled = true
            switch file.kind {
            case .extensionZip:
                await writeExtension(fileURL: file.fileURL)
            case .voice:
                await writeVoice(fileURL: file.fileURL)
            case .backup:
                isHandled = await writeBackup(fileURL: file.fileURL, fileName: file.fileName)
            case .share:
                isHandled = false
            }
            if isHandled {
                held.discard(id: id)
            } else {
                held.setProcessing(false, id: id)
            }
        }
    }

    /// Nút Lưu của ô: bảng chia sẻ của hệ thống. Lưu xong mới bỏ file; đóng bảng mà chưa lưu ⇒ ô còn nguyên.
    func shareHeldFile(id: UUID) {
        guard let file = held.file(id: id), !file.isProcessing else { return }
        Task { @MainActor in
            let isPresented = await presentShareSheet(for: file.fileURL) { [held] isCompleted in
                if isCompleted { held.discard(id: id) }
            }
            if !isPresented {
                ToastManager.shared.show(message: "Không mở được bảng chia sẻ cho \(file.fileName).", type: .error)
            }
        }
    }
}

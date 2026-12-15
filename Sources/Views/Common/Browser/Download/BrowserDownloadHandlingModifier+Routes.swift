import Foundation
import SwiftUI

/// Từng ngả của file tải xong (`BrowserDownloadRoute`). Ngả nào cũng kết thúc bằng xoá thư mục tạm của lượt tải
/// (`BrowserDownloadFiles.discard`) và bỏ dòng "đang nhập" khỏi dải tiến độ (`markDone`).
extension BrowserDownloadHandlingModifier {
    @MainActor
    func process(_ event: BrowserDownloadSession.Event) async {
        switch event {
        case .failed(let fileName, let reason):
            ToastManager.shared.show(message: "Tải \(fileName) lỗi: \(reason)", type: .error)
        case .finished(let id, let fileURL, let fileName):
            let route = BrowserDownloadRoute.classify(fileURL: fileURL)
            AppLogger.shared.log("📥 [BrowserDownload] File .\(fileURL.pathExtension.lowercased()) ⇒ \(route)")
            switch route {
            case .shelf:
                await importToShelf(id: id, fileURL: fileURL, fileName: fileName)
            case .extensionZip:
                await installExtension(id: id, fileURL: fileURL, fileName: fileName)
            case .vttsVoice:
                await importVoice(id: id, fileURL: fileURL)
            case .backup:
                await addBackup(id: id, fileURL: fileURL, fileName: fileName)
            case .share:
                await share(id: id, fileURL: fileURL)
            }
        }
    }

    // MARK: - Kệ

    /// Cùng đường với nút nhập của Kệ, lấy mọi lựa chọn mặc định của sheet xác nhận (`LocalFileShelfImporter`). File có mật
    /// khẩu / nhập lỗi ⇒ bảng chia sẻ để người dùng còn giữ được file (nhập lại ở Kệ, nơi có hỏi mật khẩu).
    @MainActor
    func importToShelf(id: UUID, fileURL: URL, fileName: String) async {
        guard let context = DownloadManager.shared.container?.mainContext else {
            AppLogger.shared.log("❌ [BrowserDownload] Chưa có ModelContainer — không nhập được file vào Kệ")
            ToastManager.shared.show(message: "Kệ chưa sẵn sàng, chưa nhập được \(fileName).", type: .error)
            await share(id: id, fileURL: fileURL)
            return
        }
        do {
            let outcome = try await LocalFileShelfImporter.importFile(at: fileURL, in: context)
            finish(id: id, fileURL: fileURL)
            ToastManager.shared.show(message: "Đã thêm \(outcome.title) vào Kệ", type: .success) {
                leaveBrowser { MainTabNavigationEvents.shared.send(.showShelfRoot) }
            }
        } catch BookImportService.ImportError.passwordRequired {
            ToastManager.shared.show(
                message: "\(fileName) có mật khẩu — lưu file rồi nhập ở Kệ để nhập mật khẩu.",
                type: .info
            )
            await share(id: id, fileURL: fileURL)
        } catch {
            AppLogger.shared.log("❌ [BrowserDownload] Nhập file vào Kệ lỗi: \(error.localizedDescription)")
            ToastManager.shared.show(message: "Không nhập được \(fileName): \(error.localizedDescription)", type: .error)
            await share(id: id, fileURL: fileURL)
        }
    }

    // MARK: - Tiện ích

    /// Zip có `plugin.json` ⇒ cài như nút "Import zip" của màn quản lý tiện ích. Không phải gói tiện ích (lỗi thiếu
    /// `plugin.json`) ⇒ về Kệ (truyện tranh / phim).
    @MainActor
    func installExtension(id: UUID, fileURL: URL, fileName: String) async {
        do {
            let installed = try await ExtensionZipImporter.install(zipAt: fileURL)
            finish(id: id, fileURL: fileURL)
            ToastManager.shared.show(message: "Đã cài tiện ích \(installed.name) v\(installed.version)", type: .success) {
                leaveBrowser { MainTabNavigationEvents.shared.send(.showExtensionsRoot) }
            }
        } catch let error where ExtensionZipImporter.isMissingManifest(error) {
            AppLogger.shared.log("[BrowserDownload] Zip không phải gói tiện ích ⇒ nhập vào Kệ")
            await importToShelf(id: id, fileURL: fileURL, fileName: fileName)
        } catch {
            AppLogger.shared.log("❌ [BrowserDownload] Cài tiện ích từ zip lỗi: \(error.localizedDescription)")
            finish(id: id, fileURL: fileURL)
            ToastManager.shared.show(message: "Không cài được tiện ích: \(error.localizedDescription)", type: .error)
        }
    }

    // MARK: - Giọng vtts

    /// Như nút nhập của sheet chọn giọng vtts (`VttsVoicePickerList.handleImportPick`): file phải nạp + đọc được một câu.
    @MainActor
    func importVoice(id: UUID, fileURL: URL) async {
        let outcome = await VttsImportedVoiceRepository.shared.importVoice(from: fileURL)
        finish(id: id, fileURL: fileURL)
        switch outcome {
        case .success(let voice):
            ToastManager.shared.show(message: "Đã nhập giọng \(voice.displayName)", type: .success) {
                presentOnBrowser { voicePickerEngine = .vtts }
            }
        case .failure(let error):
            ToastManager.shared.show(message: "Không nhập được giọng: \(error.localizedDescription)", type: .error)
        }
    }

    // MARK: - Sao lưu

    /// `BackupCoordinator.importFromFiles` chỉ **thêm** bản sao lưu vào danh sách (khôi phục là bước riêng ở màn Sao lưu &
    /// khôi phục) ⇒ hỏi đúng việc đó. Bản nhiều phần (`.fbmanifest` một mình) không ghép được ⇒ bảng chia sẻ; coordinator
    /// đang bận thì nó bỏ qua im lặng ⇒ báo trước rồi chia sẻ. Lỗi nhập: `MainTabView` hiện toast từ `lastError`.
    @MainActor
    func addBackup(id: UUID, fileURL: URL, fileName: String) async {
        let coordinator = BackupCoordinator.shared
        if fileURL.pathExtension.lowercased() == BackupMultipartArchive.manifestExtension {
            ToastManager.shared.show(
                message: "Bản sao lưu nhiều phần phải nhập đủ các phần ở Sao lưu & khôi phục — lưu file về máy trước.",
                type: .info
            )
            await share(id: id, fileURL: fileURL)
            return
        }
        guard !coordinator.isBusy else {
            ToastManager.shared.show(message: "Sao lưu đang bận — lưu file về máy rồi nhập lại sau.", type: .info)
            await share(id: id, fileURL: fileURL)
            return
        }
        guard presence.isVisible else {
            finish(id: id, fileURL: fileURL)
            return
        }
        store.downloads.markDone(id: id)
        guard let confirmed = await confirmAddBackup(fileName: fileName) else {
            BrowserDownloadFiles.discard(fileURL)
            ToastManager.shared.show(message: "Không hỏi được việc thêm \(fileName), đã bỏ file.", type: .error)
            return
        }
        guard confirmed else {
            BrowserDownloadFiles.discard(fileURL)
            return
        }
        guard !coordinator.isBusy else {
            BrowserDownloadFiles.discard(fileURL)
            ToastManager.shared.show(message: "Sao lưu đang bận, chưa thêm được \(fileName).", type: .error)
            return
        }
        await coordinator.importFromFiles(urls: [fileURL])
        BrowserDownloadFiles.discard(fileURL)
        // Lấy thông báo thành công về đây để toast bấm được (MainTabView bỏ qua vì giá trị đã bị xoá trước khi tới lượt).
        if coordinator.lastError == nil, let message = coordinator.lastMessage {
            coordinator.lastMessage = nil
            ToastManager.shared.show(message: message, type: .success) {
                presentOnBrowser { showingBackupHub = true }
            }
        }
    }

    // MARK: - Chia sẻ

    /// Loại app không dùng (kể cả `.json`) hoặc không nhập được: bảng chia sẻ của hệ thống (Lưu vào Tệp, AirDrop…), chờ
    /// bảng đóng rồi xoá file tạm. Trình duyệt đã đóng ⇒ bỏ file (tải tiếp ngoài trình duyệt nằm ngoài phạm vi).
    @MainActor
    func share(id: UUID, fileURL: URL) async {
        store.downloads.markDone(id: id)
        defer { BrowserDownloadFiles.discard(fileURL) }
        guard presence.isVisible, FileManager.default.fileExists(atPath: fileURL.path) else { return }
        if !(await presentShareSheet(for: fileURL)) {
            ToastManager.shared.show(message: "Không mở được bảng chia sẻ cho \(fileURL.lastPathComponent).", type: .error)
        }
    }

    @MainActor
    func finish(id: UUID, fileURL: URL) {
        store.downloads.markDone(id: id)
        BrowserDownloadFiles.discard(fileURL)
    }
}

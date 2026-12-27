import Foundation
import SwiftUI

/// Từng ngả của file tải xong (`BrowserDownloadRoute`). Ngả nào cũng kết thúc bằng xoá thư mục tạm của lượt tải
/// (`BrowserDownloadFiles.discard`) và bỏ dòng "đang nhập" khỏi dải tiến độ (`markDone`).
///
/// Truyện / phim vào Kệ tự nhập; tiện ích, giọng vtts và bản sao lưu **hỏi trước** (`askBeforeWriting`) — trang web tự
/// phát được lượt tải (`location.href`, `Content-Disposition: attachment`) nên thứ chạy mã hay thay dữ liệu đang có không
/// được ghi khi người dùng chưa đồng ý.
extension BrowserDownloadProcessor {
    func process(_ event: BrowserDownloadSession.Event) async {
        switch event {
        case .failed(let fileName, let reason):
            // Màn Thông báo đã có dòng lỗi riêng (`BrowserDownloadSession.failures`) ⇒ không ghi thêm dòng toast.
            ToastManager.shared.show(message: "Tải \(fileName) lỗi: \(reason)", type: .error, recordsInInbox: false)
        case .finished(let id, let fileURL, let fileName):
            // Phân loại zip đọc tới 4 MB cuối file ⇒ ngoài main.
            let route = await Task.detached(priority: .userInitiated) {
                BrowserDownloadRoute.classify(fileURL: fileURL)
            }.value
            AppLogger.shared.log("📥 [BrowserDownload] File .\(fileURL.pathExtension.lowercased()) ⇒ \(route)")
            switch route {
            case .shelf:
                await importToShelf(id: id, fileURL: fileURL, fileName: fileName)
            case .extensionZip:
                await installExtension(id: id, fileURL: fileURL, fileName: fileName)
            case .vttsVoice:
                await importVoice(id: id, fileURL: fileURL, fileName: fileName)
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
    func importToShelf(id: UUID, fileURL: URL, fileName: String) async {
        guard let context = DownloadManager.shared.container?.mainContext else {
            AppLogger.shared.log("❌ [BrowserDownload] Chưa có ModelContainer — không nhập được file vào Kệ")
            ToastManager.shared.show(message: "Kệ chưa sẵn sàng, chưa nhập được \(fileName).", type: .error)
            await share(id: id, fileURL: fileURL, announcesHold: false)
            return
        }
        do {
            let outcome = try await LocalFileShelfImporter.importFile(at: fileURL, in: context)
            finish(id: id, fileURL: fileURL)
            ToastManager.shared.show(message: "Đã thêm \(outcome.title) vào Kệ", type: .success) {
                self.leaveBrowser { MainTabNavigationEvents.shared.send(.showShelfRoot) }
            }
        } catch BookImportService.ImportError.passwordRequired {
            ToastManager.shared.show(
                message: "\(fileName) có mật khẩu — nhập từ file ở Kệ để gõ mật khẩu.",
                type: .info
            )
            await share(id: id, fileURL: fileURL, announcesHold: false)
        } catch {
            AppLogger.shared.log("❌ [BrowserDownload] Nhập file vào Kệ lỗi: \(error.localizedDescription)")
            ToastManager.shared.show(message: "Không nhập được \(fileName): \(error.localizedDescription)", type: .error)
            await share(id: id, fileURL: fileURL, announcesHold: false)
        }
    }

    // MARK: - Tiện ích

    /// Zip có `plugin.json` ⇒ hỏi rồi mới cài như nút "Import zip" của màn quản lý tiện ích (anh Bửu chọn "Hỏi trước khi
    /// cài": trang web nào cũng phát được lượt tải, cài là ghi đè tiện ích cùng `packageId`). Không phải gói tiện ích (lỗi
    /// thiếu `plugin.json` lúc đọc gói) ⇒ về Kệ (truyện tranh / phim). Huỷ ⇒ bỏ file, không đưa vào Kệ.
    func installExtension(id: UUID, fileURL: URL, fileName: String) async {
        let preview: ExtensionZipImporter.Preview
        do {
            preview = try await ExtensionZipImporter.preview(zipAt: fileURL)
        } catch let error where ExtensionZipImporter.isMissingManifest(error) {
            AppLogger.shared.log("[BrowserDownload] Zip không phải gói tiện ích ⇒ nhập vào Kệ")
            await importToShelf(id: id, fileURL: fileURL, fileName: fileName)
            return
        } catch {
            AppLogger.shared.log("❌ [BrowserDownload] Đọc gói tiện ích trong zip lỗi: \(error.localizedDescription)")
            finish(id: id, fileURL: fileURL)
            ToastManager.shared.show(message: "Không cài được tiện ích: \(error.localizedDescription)", type: .error)
            return
        }
        let confirmed = await askBeforeWriting(
            id: id, fileURL: fileURL, fileName: fileName, kind: .extensionZip(preview)
        ) {
            await confirmInstallExtension(preview)
        }
        guard confirmed else { return }
        await writeExtension(fileURL: fileURL)
        BrowserDownloadFiles.discard(fileURL)
    }

    func writeExtension(fileURL: URL) async {
        do {
            let installed = try await ExtensionZipImporter.install(zipAt: fileURL)
            ToastManager.shared.show(message: "Đã cài tiện ích \(installed.name) v\(installed.version)", type: .success) {
                self.leaveBrowser { MainTabNavigationEvents.shared.send(.showExtensionsRoot) }
            }
        } catch {
            AppLogger.shared.log("❌ [BrowserDownload] Cài tiện ích từ zip lỗi: \(error.localizedDescription)")
            ToastManager.shared.show(message: "Không cài được tiện ích: \(error.localizedDescription)", type: .error)
        }
    }

    // MARK: - Giọng vtts

    /// Hỏi rồi mới nhập, như nút nhập của sheet chọn giọng vtts (`VttsVoicePickerList.handleImportPick`): file phải nạp +
    /// đọc được một câu. Tên giọng = tên file (`targetFileName`), trùng tên ⇒ thay giọng cũ — hộp hỏi nói rõ.
    func importVoice(id: UUID, fileURL: URL, fileName: String) async {
        let targetName = VttsImportedVoiceRepository.targetFileName(for: fileURL)
        let voiceName = VttsVoice.imported(fileName: targetName).displayName
        let replacesExisting = VttsImportedVoiceRepository.fileExists(fileName: targetName)
        let confirmed = await askBeforeWriting(
            id: id, fileURL: fileURL, fileName: fileName,
            kind: .voice(name: voiceName, replacesExisting: replacesExisting)
        ) {
            await confirmImportVoice(name: voiceName, replacesExisting: replacesExisting)
        }
        guard confirmed else { return }
        await writeVoice(fileURL: fileURL)
        BrowserDownloadFiles.discard(fileURL)
    }

    func writeVoice(fileURL: URL) async {
        switch await VttsImportedVoiceRepository.shared.importVoice(from: fileURL) {
        case .success(let voice):
            ToastManager.shared.show(message: "Đã nhập giọng \(voice.displayName)", type: .success) {
                self.presentOnBrowser { $0.showVoicePicker() }
            }
        case .failure(let error):
            ToastManager.shared.show(message: "Không nhập được giọng: \(error.localizedDescription)", type: .error)
        }
    }

    // MARK: - Sao lưu

    /// `BackupCoordinator.importFromFiles` chỉ **thêm** bản sao lưu vào danh sách (khôi phục là bước riêng ở màn Sao lưu &
    /// khôi phục) ⇒ hỏi đúng việc đó. Bản nhiều phần (`.fbmanifest` một mình) không ghép được ⇒ bảng chia sẻ; coordinator
    /// đang bận thì nó bỏ qua im lặng ⇒ để file chờ ở hub. Lỗi nhập: `MainTabView` hiện toast từ `lastError`.
    func addBackup(id: UUID, fileURL: URL, fileName: String) async {
        if fileURL.pathExtension.lowercased() == BackupMultipartArchive.manifestExtension {
            ToastManager.shared.show(
                message: "Bản sao lưu nhiều phần phải nhập đủ các phần ở Sao lưu & khôi phục — lưu file về máy trước.",
                type: .info
            )
            await share(id: id, fileURL: fileURL, announcesHold: false)
            return
        }
        let confirmed = await askBeforeWriting(id: id, fileURL: fileURL, fileName: fileName, kind: .backup) {
            await confirmAddBackup(fileName: fileName)
        }
        guard confirmed else { return }
        if await writeBackup(fileURL: fileURL, fileName: fileName) {
            BrowserDownloadFiles.discard(fileURL)
        } else {
            hold(id: id, fileURL: fileURL, fileName: fileName, kind: .backup, announces: false)
        }
    }

    /// `false` = coordinator đang bận, chưa thêm (file còn nguyên).
    func writeBackup(fileURL: URL, fileName: String) async -> Bool {
        let coordinator = BackupCoordinator.shared
        guard !coordinator.isBusy else {
            ToastManager.shared.show(message: "Sao lưu đang bận, chưa thêm được \(fileName). Thử lại sau.", type: .info)
            return false
        }
        await coordinator.importFromFiles(urls: [fileURL])
        // Lấy thông báo thành công về đây để toast bấm được (MainTabView bỏ qua vì giá trị đã bị xoá trước khi tới lượt).
        if coordinator.lastError == nil, let message = coordinator.lastMessage {
            coordinator.lastMessage = nil
            ToastManager.shared.show(message: message, type: .success) {
                self.presentOnBrowser { $0.showBackupHub() }
            }
        }
        return true
    }

    // MARK: - Chia sẻ

    /// Loại app không dùng (kể cả `.json`) hoặc không nhập được: bảng chia sẻ của hệ thống (Lưu vào Tệp, AirDrop…), chờ
    /// bảng đóng rồi xoá file tạm. Trình duyệt đã đóng ⇒ chờ ở hub.
    func share(id: UUID, fileURL: URL, announcesHold: Bool = true) async {
        let fileName = fileURL.lastPathComponent
        // File từ app khác: người dùng còn bản gốc, toast lỗi ở trên là đủ.
        if isProcessingShared {
            finish(id: id, fileURL: fileURL)
            return
        }
        guard host != nil else {
            hold(id: id, fileURL: fileURL, fileName: fileName, kind: .share, announces: announcesHold)
            return
        }
        session.markDone(id: id)
        switch await shareOnBrowser(fileURL) {
        case .confirmed, .declined:
            BrowserDownloadFiles.discard(fileURL)
        case .unanswered:
            hold(id: id, fileURL: fileURL, fileName: fileName, kind: .share, announces: announcesHold)
        }
    }

    // MARK: - Hỏi trước khi ghi

    /// Khuôn chung của tiện ích / giọng / bản sao lưu: bỏ dòng "Đang nhập…" (đang chờ người dùng, chưa nhập) rồi hỏi.
    /// `true` = đồng ý, file còn nguyên cho bước ghi. Bấm Huỷ ⇒ bỏ file. Trình duyệt đã đóng / đóng giữa lúc hỏi / không hiện
    /// được hộp hỏi ⇒ file chờ ở hub.
    private func askBeforeWriting(
        id: UUID,
        fileURL: URL,
        fileName: String,
        kind: BrowserDownloadHeldStore.File.Kind,
        ask: @MainActor () async -> PromptAnswer
    ) async -> Bool {
        guard canPrompt else {
            hold(id: id, fileURL: fileURL, fileName: fileName, kind: kind)
            return false
        }
        session.markDone(id: id)
        switch await ask() {
        case .confirmed:
            return true
        case .declined:
            BrowserDownloadFiles.discard(fileURL)
            return false
        case .unanswered:
            hold(id: id, fileURL: fileURL, fileName: fileName, kind: kind)
            return false
        }
    }

    private func finish(id: UUID, fileURL: URL) {
        session.markDone(id: id)
        BrowserDownloadFiles.discard(fileURL)
    }
}

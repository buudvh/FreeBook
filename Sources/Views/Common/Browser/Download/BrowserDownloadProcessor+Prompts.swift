import SwiftUI
import UIKit

/// Bảng chia sẻ và các hộp hỏi của file tải về (cài tiện ích, nhập giọng vtts, thêm bản sao lưu) — trình bày bằng **UIKit
/// từ màn trên cùng** (`LegadoPresentationPresenter.topViewController()`), không qua `.sheet` / `.alert` của SwiftUI: trình
/// duyệt đang mở một sheet khác (Lịch sử, Cài đặt, Dịch QT, sheet chọn giọng mở từ toast…) thì SwiftUI không hiện được cái
/// thứ hai, lượt chờ không bao giờ xong và mọi file tải sau kẹt ở "Đang nhập…".
///
/// Lượt chờ xong khi bảng / hộp đóng (`completionWithItemsHandler`, nút của hộp) hoặc khi trình duyệt rời màn (màn UIKit
/// đóng theo, `BrowserDownloadProcessor.detach` trả lời `.unanswered`).
extension BrowserDownloadProcessor {
    /// Màn trên cùng đang mở / đóng dở thì chờ thêm, tối đa ~2 s.
    private static let presenterRetryCount = 14
    private static let presenterRetryNanoseconds: UInt64 = 150_000_000

    /// Bảng chia sẻ của hệ thống cho `fileURL`; `onClose(true)` = người dùng đã lưu / gửi, `false` = đóng bảng. Trả về ngay
    /// sau khi trình bày; `false` = không tìm được màn để trình bày.
    func presentShareSheet(for fileURL: URL, onClose: @escaping @MainActor (Bool) -> Void) async -> Bool {
        guard let top = await Self.promptPresenter() else { return false }
        let controller = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
        controller.completionWithItemsHandler = { _, isCompleted, _, _ in
            Task { @MainActor in onClose(isCompleted) }
        }
        if let popover = controller.popoverPresentationController {
            // iPad: bảng chia sẻ là popover, phải có chỗ neo.
            popover.sourceView = top.view
            popover.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.maxY - 80, width: 1, height: 1)
            popover.permittedArrowDirections = []
        }
        top.present(controller, animated: true)
        return true
    }

    /// Bảng chia sẻ trên trình duyệt, chờ bảng đóng.
    func shareOnBrowser(_ fileURL: URL) async -> PromptAnswer {
        let isPresented = await presentShareSheet(for: fileURL) { [weak self] isCompleted in
            self?.answerPrompt(isCompleted ? .confirmed : .declined)
        }
        guard isPresented, host != nil else { return .unanswered }
        return await waitForPrompt()
    }

    /// "Cài tiện ích <tên>?" — trang web nào cũng phát được file zip tải về, nên tiện ích (chạy JavaScript trong app) không
    /// bao giờ tự cài / tự thay bản đang cài.
    func confirmInstallExtension(_ preview: ExtensionZipImporter.Preview) async -> PromptAnswer {
        var message = "\(preview.packageId) · v\(preview.version)"
        if let installed = preview.installedVersion {
            message += "\nThay bản v\(installed) đang cài."
        }
        return await confirm(title: "Cài tiện ích \(preview.name)?", message: message, confirmTitle: "Cài")
    }

    /// "Nhập giọng <tên>?" — giọng tự nhập trùng tên thay file cũ (`VttsImportedVoiceRepository.importVoice`).
    func confirmImportVoice(name: String, replacesExisting: Bool) async -> PromptAnswer {
        let message = replacesExisting
            ? "Thay giọng tự nhập cùng tên đang có."
            : "Giọng sẽ vào danh sách giọng vtts tự nhập."
        return await confirm(title: "Nhập giọng \(name)?", message: message, confirmTitle: "Nhập")
    }

    /// Hỏi "Thêm bản sao lưu này?".
    func confirmAddBackup(fileName: String) async -> PromptAnswer {
        await confirm(
            title: "Thêm bản sao lưu này?",
            message: "\(fileName) sẽ vào danh sách của Sao lưu & khôi phục. Khôi phục là một bước riêng ở màn đó.",
            confirmTitle: "Thêm vào danh sách"
        )
    }

    /// Hộp hỏi hai nút Huỷ / `confirmTitle`; trả về khi bấm nút.
    private func confirm(title: String, message: String, confirmTitle: String) async -> PromptAnswer {
        // Màn trên cùng có thể phải chờ: trình duyệt đóng trong lúc đó thì thôi hỏi, file chờ ở hub.
        guard let top = await Self.promptPresenter(), host != nil else { return .unanswered }
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Huỷ", style: .cancel) { [weak self] _ in self?.answerPrompt(.declined) })
        alert.addAction(UIAlertAction(title: confirmTitle, style: .default) { [weak self] _ in self?.answerPrompt(.confirmed) })
        top.present(alert, animated: true)
        return await waitForPrompt()
    }

    private static func promptPresenter() async -> UIViewController? {
        for attempt in 0...presenterRetryCount {
            if let top = LegadoPresentationPresenter.topViewController() { return top }
            if attempt < presenterRetryCount {
                try? await Task.sleep(nanoseconds: presenterRetryNanoseconds)
            }
        }
        AppLogger.shared.log("❌ [BrowserDownload] Không tìm được màn trên cùng để hiện bảng chia sẻ / hộp hỏi")
        return nil
    }
}

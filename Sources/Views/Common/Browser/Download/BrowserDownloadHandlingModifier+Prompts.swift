import SwiftUI
import UIKit

/// Bảng chia sẻ và các hộp hỏi của file tải về (cài tiện ích, nhập giọng vtts, thêm bản sao lưu) — trình bày bằng **UIKit
/// từ màn trên cùng** (`LegadoPresentationPresenter.topViewController()`), không qua `.sheet` / `.alert` của SwiftUI: trình
/// duyệt đang mở một sheet khác (Lịch sử, Cài đặt, Dịch QT, sheet chọn giọng mở từ toast…) thì SwiftUI không hiện được cái
/// thứ hai, lượt chờ không bao giờ xong và mọi file tải sau kẹt ở "Đang nhập…".
///
/// Lượt chờ xong khi bảng / hộp đóng (`completionWithItemsHandler`, nút của hộp) hoặc khi trình duyệt rời màn (màn UIKit
/// đóng theo, `onDisappear` của modifier gọi `prompt.resume(false)`).
extension BrowserDownloadHandlingModifier {
    /// Màn trên cùng đang mở / đóng dở thì chờ thêm, tối đa ~2 s.
    private static let presenterRetryCount = 14
    private static let presenterRetryNanoseconds: UInt64 = 150_000_000

    /// Bảng chia sẻ của hệ thống cho `fileURL`; trả về khi bảng đóng. `false` = không tìm được màn để trình bày.
    @MainActor
    func presentShareSheet(for fileURL: URL) async -> Bool {
        guard let top = await Self.promptPresenter() else { return false }
        let gate = prompt
        let controller = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
        controller.completionWithItemsHandler = { _, _, _, _ in
            gate.resume(false)
        }
        if let popover = controller.popoverPresentationController {
            // iPad: bảng chia sẻ là popover, phải có chỗ neo.
            popover.sourceView = top.view
            popover.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.maxY - 80, width: 1, height: 1)
            popover.permittedArrowDirections = []
        }
        top.present(controller, animated: true)
        _ = await gate.wait()
        return true
    }

    /// "Cài tiện ích <tên>?" — trang web nào cũng phát được file zip tải về, nên tiện ích (chạy JavaScript trong app) không
    /// bao giờ tự cài / tự thay bản đang cài. `nil` = không tìm được màn để hỏi.
    @MainActor
    func confirmInstallExtension(_ preview: ExtensionZipImporter.Preview) async -> Bool? {
        var message = "\(preview.packageId) · v\(preview.version)"
        if let installed = preview.installedVersion {
            message += "\nThay bản v\(installed) đang cài."
        }
        return await confirm(title: "Cài tiện ích \(preview.name)?", message: message, confirmTitle: "Cài")
    }

    /// "Nhập giọng <tên>?" — giọng tự nhập trùng tên thay file cũ (`VttsImportedVoiceRepository.importVoice`).
    @MainActor
    func confirmImportVoice(name: String, replacesExisting: Bool) async -> Bool? {
        let message = replacesExisting
            ? "Thay giọng tự nhập cùng tên đang có."
            : "Giọng sẽ vào danh sách giọng vtts tự nhập."
        return await confirm(title: "Nhập giọng \(name)?", message: message, confirmTitle: "Nhập")
    }

    /// Hỏi "Thêm bản sao lưu này?" — `nil` = không tìm được màn để hỏi.
    @MainActor
    func confirmAddBackup(fileName: String) async -> Bool? {
        await confirm(
            title: "Thêm bản sao lưu này?",
            message: "\(fileName) sẽ vào danh sách của Sao lưu & khôi phục. Khôi phục là một bước riêng ở màn đó.",
            confirmTitle: "Thêm vào danh sách"
        )
    }

    /// Hộp hỏi hai nút Huỷ / `confirmTitle`; trả về khi bấm nút. `nil` = không tìm được màn để hỏi.
    @MainActor
    private func confirm(title: String, message: String, confirmTitle: String) async -> Bool? {
        guard let top = await Self.promptPresenter() else { return nil }
        let gate = prompt
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Huỷ", style: .cancel) { _ in gate.resume(false) })
        alert.addAction(UIAlertAction(title: confirmTitle, style: .default) { _ in gate.resume(true) })
        top.present(alert, animated: true)
        return await gate.wait()
    }

    @MainActor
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

import SwiftUI

/// Mục **"Cần xem"** của sheet hub (1.3.1410, anh Bửu: "Trong app có tự thông báo khi có truyện bị xoá ext ở kệ sách và
/// thông báo khi có cập nhật, đem chúng vào sheet hub" — duyệt mockup https://claude.ai/artifact/VobhsRhkbeNPob2RY9CNDo):
/// nằm ngay dưới bốn dòng cố định, trên mục "Đang chạy"; chỉ có mặt khi có ít nhất một tin. Thay hai dải báo của Kệ
/// (`MissingSourceRebindBanner`, `AppUpdateBanner` — đã bỏ).
///
/// - **"Có bản mới 1.3.x · Xem thay đổi"** (`AppUpdateRepository.showsNotice`): chạm ⇒ trang con "Bản cập nhật mới" trong
///   sheet (`FloatingHubAppUpdatePage`); × ⇒ ẩn tới khi có bản mới hơn (`dismissNotice`).
/// - **Truyện mất nguồn** (`MissingSourceRebindCoordinator.hasNotice`; danh sách do `MissingSourceRebindProbe` dò ở Kệ):
///   "“Tên” mất nguồn · Chuyển sang X?" hoặc "N truyện mất nguồn", nút "Chuyển" chạy cho mọi truyện chờ hỏi, × ẩn trong
///   phiên. Đang chuyển ⇒ chữ tiến độ + vòng xoay. Bấm được ở **mọi màn** (`requiresShelfRoot: false`, như sheet nhấn
///   giữ); truyện đang mở màn của nó (Chi tiết, Reader, màn đọc / xem / nghe — `OpenBookScreenRegistry`, 1.3.1411) thì lượt
///   bỏ qua, báo toast và để lại ô.
///
/// - **Kết quả chuyển nguồn** (1.3.1413, `MissingSourceRebindCoordinator.results`): "N truyện chưa chuyển được nguồn" /
///   "Đã chuyển nguồn N truyện", chạm ⇒ trang con từng truyện (`FloatingHubRebindResultsPage`).
///
/// - **File trình duyệt tải xong** (1.3.1421, `BrowserDownloadHeldStore`): vẽ ở `FloatingHubDownloadNoticeRows`.
///
/// Nút hub nháy khi có tin (`FloatingHubPresentationReader+Notices`). Cùng khung ô với `FloatingHubActivitySection` (icon
/// 17 pt khung 28, chữ 15 / 12, `hubSheetPanelRow`); nút × / "Chuyển" là **anh em** của nút chính (Button lồng Button thì
/// chạm rơi vào nút ngoài).
struct FloatingHubNoticeSection: View {
    let onOpenUpdate: () -> Void
    let onOpenRebindResults: () -> Void
    let onShareDownload: (UUID) -> Void

    private var updates: AppUpdateRepository { .shared }
    private var rebind: MissingSourceRebindCoordinator { .shared }

    var body: some View {
        let update = updates.showsNotice ? updates.pendingUpdate : nil
        let showsRebind = rebind.hasNotice
        let results = rebind.results
        let downloads = BrowserDownloadHeldStore.shared.files
        if update != nil || showsRebind || !results.isEmpty || !downloads.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Cần xem")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
                    .padding(.leading, 4)
                if let update {
                    updateRow(update)
                }
                if showsRebind {
                    rebindRow
                }
                if !results.isEmpty {
                    resultsRow(results)
                }
                FloatingHubDownloadNoticeRows(files: downloads, onShare: onShareDownload)
            }
        }
    }

    // MARK: - Bản app mới

    private func updateRow(_ update: AppUpdateInfo) -> some View {
        HStack(spacing: 4) {
            Button(action: onOpenUpdate) {
                HStack(spacing: 12) {
                    icon("arrow.down.square")
                    texts(title: "Có bản mới \(update.version)", detail: "Xem thay đổi")
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Có bản mới \(update.version)"))
            .accessibilityHint(Text("Xem thay đổi"))

            dismissButton { updates.dismissNotice() }
        }
        .hubSheetPanelRow()
    }

    // MARK: - Truyện mất nguồn

    private var rebindRow: some View {
        HStack(spacing: 8) {
            icon("arrow.triangle.swap")
            if rebind.isRunning {
                texts(title: "Đang chuyển nguồn", detail: rebind.statusText)
                Spacer(minLength: 0)
                ProgressView()
                    .padding(.trailing, 8)
            } else {
                let message = rebindMessage
                texts(title: message.title, detail: message.detail)
                Spacer(minLength: 0)
                Button("Chuyển", action: switchPending)
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityLabel(Text("Chuyển nguồn"))
                dismissButton { rebind.isNoticeDismissed = true }
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .hubSheetPanelRow()
    }

    /// Kết quả các lượt chuyển (1.3.1413): chạm ⇒ trang con từng truyện, × ⇒ xoá danh sách.
    private func resultsRow(_ results: [MissingSourceRebindResult]) -> some View {
        let switched = results.filter(\.isSwitched).count
        let failed = results.count - switched
        let title = failed > 0 ? "\(failed) truyện chưa chuyển được nguồn" : "Đã chuyển nguồn \(switched) truyện"
        let detail = failed > 0 && switched > 0 ? "Đã chuyển \(switched) truyện · Xem từng truyện" : "Xem từng truyện"
        return HStack(spacing: 4) {
            Button(action: onOpenRebindResults) {
                HStack(spacing: 12) {
                    icon(failed > 0 ? "exclamationmark.circle" : "checkmark.circle")
                    texts(title: title, detail: detail)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            dismissButton { rebind.clearResults() }
        }
        .hubSheetPanelRow()
    }

    /// Một truyện: tên (ba cấp dịch + phồn → giản của truyện, đã viết hoa chữ đầu) + tiện ích đích; nhiều truyện: số truyện.
    private var rebindMessage: (title: String, detail: String) {
        let pending = rebind.pending
        guard pending.count == 1, let only = pending.first else {
            return ("\(pending.count) truyện mất nguồn", "Có nguồn khớp link")
        }
        let title = BookDisplayTranslation.title(
            only.title,
            BookDisplayTranslation.listOptions(bookId: only.bookId, packageId: only.oldPackageId)
        )
        let extName = only.packageIds.first.flatMap { ExtensionLibraryRepository.snapshot(packageId: $0)?.name } ?? ""
        return ("“\(title)” mất nguồn", extName.isEmpty ? "Có nguồn khớp link" : "Chuyển sang \(extName)?")
    }

    /// Chạy cho mọi truyện chờ hỏi. Cửa sổ hub không có `modelContext` trong môi trường ⇒ lấy `mainContext` của container
    /// chung (`FloatingHubWindowManager.modelContainer`, cùng chỗ trang Thông báo lấy). `pending` do coordinator rút khi
    /// lượt thật sự bắt đầu (đang có lượt khác ⇒ giữ nguyên); truyện đang mở màn của nó bị bỏ qua và quay lại `pending`.
    private func switchPending() {
        guard let container = FloatingHubWindowManager.shared.modelContainer else {
            AppLogger.shared.log("❌ [SourceRebind] Sheet hub chưa có modelContainer, không chuyển được")
            return
        }
        MissingSourceRebindRunner.start(
            rebind.pending,
            isInteractive: true,
            requiresShelfRoot: false,
            context: container.mainContext
        )
    }

    // MARK: - Mảnh chung

    private func icon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Color.accentColor)
            .frame(width: 28, height: 28)
    }

    private func texts(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.primary)
                .lineLimit(1)
                .truncationMode(.tail)
            Text(detail)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }

    private func dismissButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 32, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Ẩn"))
    }
}

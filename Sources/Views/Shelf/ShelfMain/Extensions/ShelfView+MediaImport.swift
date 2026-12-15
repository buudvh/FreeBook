import SwiftUI
import SwiftData

/// Nhập truyện tranh (một file CBZ/ZIP = cả bộ) và phim (một/nhiều file MP4/MOV/M4V = một phim) từ bộ chọn file của
/// Kệ sách — tầng điều phối UI; việc nặng nằm ở `Sources/Services/Import/Media/`.
///
/// - `onPick` của bộ chọn file chỉ **ghi lại** các file (`queuedPickedFiles`); việc thật chạy khi sheet bộ chọn đã đóng
///   hẳn (`onDismiss`, dự phòng 1 giây nếu `onDismiss` không tới) — mở sheet xác nhận lúc sheet bộ chọn còn đang trượt
///   xuống thì sheet mới không hiện (cùng lý do với `queuedBrowserBook`).
/// - Phân loại theo đuôi (`LocalMediaImportRoute`): sách chữ đi luồng cũ `importLocalBook`; chọn nhiều file lẫn loại ⇒
///   báo lỗi, không nhập gì.
/// - Ghi sách ở `LocalMediaBookCommitter` (dùng chung với file tải về từ trình duyệt): sách được tạo **trước** rồi mới
///   chuyển ảnh/phim; lỗi giữa chừng ⇒ xoá hẳn sách bằng `BookStorageManager` để không còn sách dở.
@MainActor
extension ShelfView {
    // MARK: - Bộ chọn file

    internal func queuePickedFiles(_ urls: [URL]) {
        queuedPickedFiles = urls
        // Dự phòng: `onDismiss` của sheet bộ chọn không tới thì vẫn chạy (hàm tự bỏ qua khi hàng chờ đã rỗng).
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            runQueuedPickedFiles()
        }
    }

    internal func runQueuedPickedFiles() {
        let urls = queuedPickedFiles
        queuedPickedFiles = []
        guard let route = LocalMediaImportRoute.route(for: urls) else { return }
        switch route {
        case .text(let url):
            importLocalBook(from: url)
        case .archive(let url):
            // ZIP/CBZ: có video ⇒ một phim (sheet "Nhập phim"), không có ⇒ truyện tranh (1.3.731).
            prepareMediaImport(log: "file nén") {
                switch try LocalMediaArchiveImporter.prepare(pickedURL: url) {
                case .comic(let plan):
                    await MainActor.run { self.pendingComicImport = plan }
                case .video(let plan):
                    await MainActor.run { self.pendingVideoImport = plan }
                }
            }
        case .video(let urls):
            prepareMediaImport(log: "phim") {
                let plan = try LocalVideoImporter.prepare(pickedURLs: urls)
                await MainActor.run { self.pendingVideoImport = plan }
            }
        case .rejected(let message):
            LocalMediaImportRoute.discardPickedCopies(urls)
            AppLogger.shared.log("⚠️ [MediaImport] Từ chối \(urls.count) file: \(message)")
            ToastManager.shared.show(message: message, type: .error)
        }
    }

    /// Chuẩn bị (giải nén / nhận file) ở tiến trình nền dưới overlay "Đang phân tích file..."; sheet xác nhận tắt overlay
    /// khi hiện.
    private func prepareMediaImport(log kind: String, _ work: @escaping @Sendable () async throws -> Void) {
        isParsingImport = true
        Task.detached(priority: .userInitiated) {
            do {
                try await work()
            } catch {
                await MainActor.run {
                    self.isParsingImport = false
                    AppLogger.shared.log("❌ [MediaImport] Lỗi chuẩn bị nhập \(kind): \(error.localizedDescription)")
                    ToastManager.shared.show(message: "Lỗi nhập \(kind): \(error.localizedDescription)", type: .error)
                }
            }
        }
    }

    // MARK: - Sheet xác nhận

    /// Hai sheet xác nhận, gắn trên một view rỗng trong `ZStack` của Kệ sách để `ShelfView.swift` chỉ thêm một dòng.
    internal var mediaImportSheetHost: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .glassPremeasuredSheet(item: $pendingComicImport, key: "Nhập truyện tranh") { plan in
                LocalComicImportSheet(
                    plan: plan,
                    onConfirm: { title in performComicImport(plan, title: title) },
                    onDiscard: { LocalMediaImportWorkspace.discard(plan.workDirectory) }
                )
                .onAppear { isParsingImport = false }
            }
            .glassPremeasuredSheet(item: $pendingVideoImport, key: "Nhập phim") { plan in
                LocalVideoImportSheet(
                    plan: plan,
                    onConfirm: { title in performVideoImport(plan, title: title) },
                    onDiscard: { LocalMediaImportWorkspace.discard(plan.workDirectory) }
                )
                .onAppear { isParsingImport = false }
            }
    }

    // MARK: - Nhập

    /// Ghi sách qua `LocalMediaBookCommitter` (service dùng chung với file tải về từ trình duyệt); ở đây chỉ còn toast +
    /// chuyển sang tab Kệ.
    private func performComicImport(_ plan: LocalComicImportPlan, title: String) {
        pendingComicImport = nil
        runMediaCommit {
            try await LocalMediaBookCommitter.commitComic(plan, title: title, in: modelContext)
        }
    }

    private func performVideoImport(_ plan: LocalVideoImportPlan, title: String) {
        pendingVideoImport = nil
        runMediaCommit {
            try await LocalMediaBookCommitter.commitVideo(plan, title: title, in: modelContext)
        }
    }

    private func runMediaCommit(_ commit: @escaping () async throws -> LocalMediaBookCommitter.Outcome) {
        Task {
            do {
                let outcome = try await commit()
                ToastManager.shared.show(message: "Đã nhập thành công: \(outcome.title)", type: .success)
                self.selectedTab = .shelf
            } catch LocalMediaBookCommitter.CommitError.createBookFailed {
                ToastManager.shared.show(message: "Lỗi tạo sách trong CSDL", type: .error)
            } catch {
                ToastManager.shared.show(message: "Lỗi nhập: \(error.localizedDescription)", type: .error)
            }
        }
    }
}

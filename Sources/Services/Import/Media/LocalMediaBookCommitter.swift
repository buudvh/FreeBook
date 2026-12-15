import Foundation
import SwiftData

/// Ghi truyện tranh (`LocalComicImportPlan`) hoặc phim (`LocalVideoImportPlan`) **đã chuẩn bị** vào Kệ.
///
/// Tách nguyên văn từ `ShelfView+MediaImport.performMediaImport` để nút nhập của Kệ và file tải về từ trình duyệt
/// (`LocalFileShelfImporter`) đi **một** đường. Không toast, không đổi tab (`SERVICE_TOAST_COUPLING`): người gọi hiện kết
/// quả.
///
/// Sách được tạo **trước** (qua `BookTransactionCoordinator`, `url` `local://` giữ `isLocalBook`, `host` nil để manifest
/// khớp URL chương thô) rồi mới chuyển ảnh / phim ngoài main với tiến độ ở `BookImportProgressCenter`. Lỗi giữa chừng ⇒
/// xoá hẳn sách bằng `BookStorageManager` (dọn `comics/` / `videos/`, mục lục, bìa) để không còn sách dở. Thư mục làm việc
/// của lượt nhập luôn bị xoá khi xong.
@MainActor
enum LocalMediaBookCommitter {
    struct Outcome: Sendable {
        let bookId: String
        let title: String
        let packageId: String
    }

    enum CommitError: LocalizedError {
        case createBookFailed

        var errorDescription: String? {
            switch self {
            case .createBookFailed: return "Lỗi tạo sách trong CSDL"
            }
        }
    }

    static func commitComic(_ plan: LocalComicImportPlan, title: String, in context: ModelContext) async throws -> Outcome {
        try await commit(
            title: title,
            packageId: LocalMediaPackage.comicPackageId,
            desc: "Truyện tranh nhập từ file \(plan.fileName).",
            unit: "chương",
            workDirectory: plan.workDirectory,
            in: context
        ) { bookId, progress in
            try await LocalComicImporter.commit(plan, bookId: bookId, progress: progress)
        }
    }

    static func commitVideo(_ plan: LocalVideoImportPlan, title: String, in context: ModelContext) async throws -> Outcome {
        try await commit(
            title: title,
            packageId: LocalMediaPackage.videoPackageId,
            desc: "Phim nhập từ \(plan.episodes.count) file video trên máy.",
            unit: "tập",
            workDirectory: plan.workDirectory,
            in: context
        ) { bookId, progress in
            try await LocalVideoImporter.commit(plan, bookId: bookId, progress: progress)
        }
    }

    private static func commit(
        title: String,
        packageId: String,
        desc: String,
        unit: String,
        workDirectory: URL,
        in context: ModelContext,
        work: @escaping @Sendable (String, @escaping @Sendable (Int, Int) async -> Void) async throws -> Data?
    ) async throws -> Outcome {
        let bookId = UUID().uuidString
        let progressCenter = BookImportProgressCenter.shared
        progressCenter.begin(title: title, message: "Đang tạo sách mới...")

        let command = AddBookToShelfCommand(
            bookId: bookId,
            title: title,
            author: "Local",
            coverUrl: "",
            desc: desc,
            detailUrl: "local://\(bookId)",
            sourceName: "Local",
            sourceUrl: "local://\(bookId)",
            extensionPackageId: packageId,
            currentChapterIndex: 0,
            currentChapterPage: 0,
            currentChapterTitle: "",
            isOnShelf: true,
            isHistory: false,
            host: nil
        )
        guard case .success = BookTransactionCoordinator.shared.addBookToShelf(command: command, in: context) else {
            progressCenter.end()
            LocalMediaImportWorkspace.discard(workDirectory)
            AppLogger.shared.log("❌ [MediaImport] Không tạo được sách \(packageId) trong CSDL")
            throw CommitError.createBookFailed
        }

        let container = context.container
        do {
            let coverData = try await Task.detached(priority: .userInitiated) {
                try await work(bookId) { done, total in
                    await MainActor.run {
                        BookImportProgressCenter.shared.update(
                            message: "Đang nhập \(unit) \(done)/\(total)",
                            fraction: total > 0 ? Double(done) / Double(total) : nil
                        )
                    }
                }
            }.value
            if let coverData {
                _ = ImageCacheManager.shared.saveCover(data: coverData, for: bookId)
            }
            LocalMediaImportWorkspace.discard(workDirectory)
            progressCenter.end()
            AppLogger.shared.log("✅ [MediaImport] Đã nhập \(packageId): \(title)")
            return Outcome(bookId: bookId, title: title, packageId: packageId)
        } catch {
            LocalMediaImportWorkspace.discard(workDirectory)
            do {
                try await BookStorageManager.shared.deleteBookAsync(bookId: bookId, container: container)
            } catch {
                AppLogger.shared.log("❌ [MediaImport] Không xoá được sách nhập dở \(bookId): \(error.localizedDescription)")
            }
            progressCenter.end()
            AppLogger.shared.log("❌ [MediaImport] Lỗi nhập \(packageId): \(error.localizedDescription)")
            throw error
        }
    }
}

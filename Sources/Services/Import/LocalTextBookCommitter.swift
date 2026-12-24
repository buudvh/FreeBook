import Foundation
import SwiftData

/// Ghi một truyện chữ **đã bóc tách** (`BookImportService.parse`) vào Kệ: tạo `Book` qua `BookTransactionCoordinator`,
/// lưu bìa nhúng, dịch tên chương, ghi mục lục `ChapterStore` + nội dung `.bin`; tiến độ ở `BookImportProgressCenter`
/// (overlay của Kệ sách + khối "Đang chạy" của màn Thông báo cùng đọc).
///
/// Tách nguyên văn từ `ShelfView+BookImport.performImport` để nút nhập của Kệ và file tải về từ trình duyệt
/// (`LocalFileShelfImporter`) đi **một** đường. Không toast, không đổi tab (`SERVICE_TOAST_COUPLING`): người gọi hiện kết
/// quả. File tạm `tempFileUrl` luôn bị xoá khi xong, dù thành công hay lỗi. Giữ hành vi cũ: lỗi giữa lúc ghi chương
/// **không** xoá sách đã tạo.
@MainActor
enum LocalTextBookCommitter {
    struct Outcome: Sendable {
        let bookId: String
        /// Tên hiển thị (đã qua dịch + phồn → giản theo nguồn "local", `Book.title` vẫn là tên gốc) — cho toast.
        let displayTitle: String
        let chapterCount: Int
    }

    enum CommitError: LocalizedError {
        case createBookFailed

        var errorDescription: String? {
            switch self {
            case .createBookFailed: return "Lỗi tạo sách local trong CSDL"
            }
        }
    }

    /// `context` phải là context của main (cùng context SwiftData của màn gọi) — sách vừa tạo hiện ngay ở Kệ.
    static func commit(
        parsed: ParsedBook,
        fileName: String,
        tempFileUrl: URL,
        in context: ModelContext
    ) async throws -> Outcome {
        let newBookId = UUID().uuidString
        let totalChapters = parsed.chapters.count
        let importChapters = parsed.chapters

        let progressCenter = BookImportProgressCenter.shared
        // Chỉ chữ hiển thị (`Book.title` vẫn ghi tên gốc): ba cấp của popup dịch + phồn → giản, nguồn "local". Gọi thẳng
        // `ChineseTextPipeline` — đúng cái `BookDisplayTranslation.text(_:options(bookId:packageId:))` của View bọc lại.
        let displayTitle = ChineseTextPipeline.meta(
            parsed.title,
            ChineseTextPipeline.options(bookId: newBookId, packageId: "local")
        )
        progressCenter.begin(title: displayTitle, message: "Đang chuẩn bị file...")
        defer {
            try? FileManager.default.removeItem(at: tempFileUrl)
            progressCenter.end()
        }

        progressCenter.update(message: "Đang tạo cuốn sách mới...", fraction: nil)
        let cmd = AddBookToShelfCommand(
            bookId: newBookId,
            title: parsed.title,
            author: parsed.author ?? "Local",
            coverUrl: parsed.remoteCoverUrl ?? "",
            desc: parsed.desc ?? "Truyện nhập cục bộ từ file \(fileName).",
            detailUrl: "local://\(newBookId)",
            sourceName: "Local",
            sourceUrl: "local://\(newBookId)",
            extensionPackageId: "local",
            currentChapterIndex: 0,
            currentChapterPage: 0,
            currentChapterTitle: "",
            isOnShelf: true,
            isHistory: false,
            host: "local://"
        )
        guard case .success(let newBook) = BookTransactionCoordinator.shared.addBookToShelf(command: cmd, in: context) else {
            AppLogger.shared.log("❌ [ShelfImport] Không tạo được sách local trong CSDL")
            throw CommitError.createBookFailed
        }

        // Bìa nhúng trong file: ghi thẳng vào cache bìa local như popup "Đổi ảnh bìa" (`BookCoverReplacer`) đang làm và để `coverUrl` rỗng —
        // `BookCoverView` ưu tiên file bìa local trước `AsyncImage(coverUrl)`.
        if let coverData = parsed.coverData {
            _ = ImageCacheManager.shared.saveCover(data: coverData, for: newBookId)
        }

        do {
            progressCenter.update(message: "Đang dịch tên chương...", fraction: nil)
            // `title_trans` luôn đã qua phồn → giản của truyện (1.3.845): truyện TXT mới theo nguồn "local" ⇒ Tất cả.
            let convertsTitles = TranslationConfigStore.shared.convertsTraditionalToSimplified(
                bookId: newBookId,
                packageId: "local"
            )
            let snapshots = await Task.detached(priority: .userInitiated) {
                importChapters.enumerated().map { index, chapter in
                    ChapterMetadataSnapshot(
                        title: chapter.title,
                        url: "local://\(newBookId)/chapter/\(index)",
                        index: index,
                        titleTrans: TranslateUtils.translateChapterTitle(
                            chapter.title,
                            bookId: newBookId,
                            shouldConvertTraditionalToSimplified: convertsTitles
                        )
                    )
                }
            }.value
            _ = try await ChapterStore.shared.replaceFullTOC(bookId: newBookId, chapters: snapshots, protectedTTS: nil)

            for (idx, chapData) in importChapters.enumerated() {
                let meta = snapshots[idx]
                let (offset, length) = try await BookBinManager.shared.writeChapterContent(
                    bookId: newBookId,
                    content: chapData.content
                )
                try await ChapterStore.shared.upsertCachedChapter(
                    bookId: newBookId,
                    metadata: meta,
                    isCached: true,
                    offset: offset,
                    length: length
                )

                if ChapterStoreConfiguration.enableSwiftDataTOCWrite {
                    let res = BookTransactionCoordinator.shared.insertChapterDTO(
                        bookId: newBook.bookId,
                        title: chapData.title,
                        url: meta.url,
                        index: idx,
                        isCached: true,
                        offset: offset,
                        length: length,
                        titleTrans: meta.titleTrans,
                        in: context
                    )
                    if case .failure(let err) = res {
                        AppLogger.shared.log("⚠️ [ShelfImport] Failed to insert chapter \(idx): \(err.localizedDescription)")
                    }
                }

                // Cập nhật tiến độ sau mỗi 50 chương và nhường thread (sleep 1ms) để tránh treo/khựng UI
                if idx % 50 == 0 || idx == totalChapters - 1 {
                    let progress = Double(idx + 1) / Double(totalChapters)
                    progressCenter.update(
                        message: "Đang nhập chương \(idx + 1)/\(totalChapters) (\(Int(progress * 100))%)",
                        fraction: progress
                    )
                    try? await Task.sleep(nanoseconds: 1_000_000) // Sleep 1ms
                }
            }

            progressCenter.update(message: "Đang ghi dữ liệu xuống bộ nhớ...", fraction: nil)
            AppLogger.shared.log("✅ Đã nhập thành công truyện: \(parsed.title) (\(totalChapters) chương)")
            return Outcome(bookId: newBookId, displayTitle: displayTitle, chapterCount: totalChapters)
        } catch {
            AppLogger.shared.log("❌ Lỗi khi lưu dữ liệu nhập từ file: \(error.localizedDescription)")
            throw error
        }
    }
}

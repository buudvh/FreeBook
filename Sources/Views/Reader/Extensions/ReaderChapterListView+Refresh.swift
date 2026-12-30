import SwiftUI

extension ReaderChapterListView {
    internal func refreshChapters() {
        // Lỗi trước khi gọi nguồn ⇒ không có link để mở (nút đỏ chỉ còn "↻ Lỗi").
        tocErrorLink = nil
        guard let ext else {
            errorMessage = "Không tìm thấy tiện ích bóc tách!"
            ToastManager.shared.show(message: errorMessage, type: .error)
            return
        }
        let url = localBook?.detailUrl ?? bookDetailUrl ?? ""
        guard !url.isEmpty else {
            errorMessage = "Đường dẫn truyện không hợp lệ!"
            ToastManager.shared.show(message: errorMessage, type: .error)
            return
        }

        isUpdating = true
        errorMessage = ""
        Task {
            do {
                // Cùng quy tắc với BookDetail: `page.js` trả rỗng ⇒ mục lục ở chính url chi tiết; trang nào rỗng ⇒ lỗi,
                // không ghi đè (trước đây `page.js` trả `[]` ở đây = 0 chương ⇒ xoá sạch mục lục đã lưu).
                let snapshot = ExtensionExecutionSnapshot(
                    packageId: ext.packageId,
                    name: ext.name,
                    localPath: ext.localPath,
                    downloadUrl: ext.downloadUrl,
                    configJson: ext.configJson
                )
                let context = SourceRuntimeContext(bookId: bookId, bookUrl: url, bookName: localBook?.title, bookAuthor: localBook?.author, isInteractive: true)
                let allChapters = try await BookDetailLoader.shared.fetchFullTOC(snapshot: snapshot, url: url, host: localBook?.host, context: context).chapters

                if let book = localBook {
                    let fullTOCSnapshots = allChapters.enumerated().map { index, item in
                        ChapterMetadataSnapshot(
                            title: item.name,
                            url: item.url,
                            index: index,
                            host: item.host,
                            isSection: item.isSection,
                            access: item.access
                        )
                    }

                    // Không tự diff ở đây nữa: `saveChapterList` → `ChapterTOCDiff` đã làm việc đó ngay trên
                    // dữ liệu vừa `fetchOrderedTOC` bên trong engine. Trước đây tầng này còn fetch toàn bộ mục lục
                    // lần nữa và dựng 2×N chuỗi identity chỉ để biết "có gì đổi không".
                    let readerOldIndex = currentChapterIndex
                    let oldTOC = (try? await ChapterStore.shared.fetchOrderedTOC(bookId: book.bookId)) ?? []
                    let readerOldUrl = oldTOC.first(where: { $0.index == readerOldIndex })?.url ?? ""
                    // Chỉ đổi tên / trạng thái khoá, chương vẫn đúng chỗ ⇒ Reader giữ nguyên chỗ đang đọc.
                    let keepsChapterOrder = oldTOC.map(\.url) == fullTOCSnapshots.map(\.url)

                    let ttsIsActive = TTSManager.shared.playingBookId == book.bookId && TTSManager.shared.playingChapterIndex >= 0 && (TTSManager.shared.isPlaying || TTSManager.shared.showFloatingWidget || !TTSManager.shared.playingChapterUrl.isEmpty)
                    let ttsOldIndex = ttsIsActive ? TTSManager.shared.playingChapterIndex : nil
                    let ttsOldUrl = ttsIsActive ? TTSManager.shared.playingChapterUrl : ""

                    let protectedTTS: ProtectedTTSChapter? = ttsIsActive ? ProtectedTTSChapter(bookId: book.bookId, index: ttsOldIndex!, url: ttsOldUrl) : nil

                    let saveResult = try await ChapterContentRepository.shared.saveChapterList(
                        bookId: book.bookId,
                        createSnapshot: nil,
                        chapters: fullTOCSnapshots,
                        mode: .replaceFullTOC,
                        protectedTTSChapter: protectedTTS
                    )
                    let totalCount = saveResult.totalChapters

                    // Engine không ghi hàng nào ⇒ mục lục y nguyên (giữ đúng luồng và câu thông báo cũ).
                    if saveResult.inserted == 0, saveResult.updated == 0, saveResult.deleted == 0 {
                        store.updateChapters(totalCount: totalCount, onlineChapters: [])
                        ToastManager.shared.show(message: "Mục lục đã mới nhất", type: .success)
                        let result = LocalTOCRefreshResult(
                            totalCount: totalCount,
                            readerOldIndex: readerOldIndex,
                            readerNewIndex: readerOldIndex,
                            ttsOldIndex: ttsOldIndex,
                            ttsNewIndex: ttsOldIndex,
                            isTOCUnchanged: true
                        )
                        onLocalTOCRefreshed?(result)
                        isUpdating = false
                        return
                    }

                    store.updateChapters(totalCount: totalCount, onlineChapters: [])

                    let normReaderOldUrl = readerOldUrl.trimmingCharacters(in: .whitespacesAndNewlines)
                    let readerNewIndex = fullTOCSnapshots.firstIndex(where: { $0.url.trimmingCharacters(in: .whitespacesAndNewlines) == normReaderOldUrl }) ?? min(readerOldIndex, max(0, totalCount - 1))
                    let isReaderRemoved = !normReaderOldUrl.isEmpty && !fullTOCSnapshots.contains(where: { $0.url.trimmingCharacters(in: .whitespacesAndNewlines) == normReaderOldUrl })

                    let normTTSOldUrl = ttsOldUrl.trimmingCharacters(in: .whitespacesAndNewlines)
                    let ttsNewIndex = !normTTSOldUrl.isEmpty ? fullTOCSnapshots.firstIndex(where: { $0.url.trimmingCharacters(in: .whitespacesAndNewlines) == normTTSOldUrl }) : nil
                    let isTTSRemoved = !normTTSOldUrl.isEmpty && ttsNewIndex == nil

                    let result = LocalTOCRefreshResult(
                        totalCount: totalCount,
                        readerOldIndex: readerOldIndex,
                        readerNewIndex: readerNewIndex,
                        ttsOldIndex: ttsOldIndex,
                        ttsNewIndex: ttsNewIndex,
                        isTOCUnchanged: keepsChapterOrder,
                        isReaderChapterRemoved: isReaderRemoved,
                        isTTSChapterRemoved: isTTSRemoved
                    )

                    // `inserted` chính là số hàng mới engine vừa ghi ⇒ không cần đếm lại mục lục cũ để trừ.
                    let addedChapters = saveResult.inserted
                    let toastMessage = addedChapters > 0 ? "Đã thêm \(addedChapters) chương mới" : "Đã cập nhật mục lục"
                    ToastManager.shared.show(message: toastMessage, type: .success)
                    onLocalTOCRefreshed?(result)
                } else {
                    let oldCount = onlineChapters.count
                    onlineChapters = allChapters
                    store.updateChapters(totalCount: allChapters.count, onlineChapters: allChapters)
                    let added = max(0, allChapters.count - oldCount)
                    let result = LocalTOCRefreshResult(
                        totalCount: allChapters.count,
                        readerOldIndex: currentChapterIndex,
                        readerNewIndex: currentChapterIndex,
                        isTOCUnchanged: added == 0
                    )
                    ToastManager.shared.show(message: added == 0 ? "Mục lục đã mới nhất" : "Đã thêm \(added) chương mới", type: .success)
                    onLocalTOCRefreshed?(result)
                }
                isUpdating = false
            } catch {
                // Cùng cách dựng link với "Tải lại lỗi" của Chi tiết: URL fetch lỗi ⇒ URL fetch cuối ⇒ URL chi tiết truyện.
                tocErrorLink = SourceErrorLink.resolve(from: error, fallback: url, host: localBook?.host)
                errorMessage = "Lỗi cập nhật: \(error.localizedDescription)"
                isUpdating = false
                ToastManager.shared.show(message: errorMessage, type: .error)
            }
        }
    }
}

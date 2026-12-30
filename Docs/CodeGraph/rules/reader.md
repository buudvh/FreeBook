# Quy chuẩn: Reader

> Tách nguyên văn từ `rules.md` (1.3.1416), thẩm quyền ngang `rules.md`. File dài: `grep -n "^## "` rồi chỉ đọc mục khớp việc đang làm.

## Danh sách chương Reader, panel bôi đen & nút kệ trong Reader (1.3.604, 1.3.606)

* **Danh sách chương Reader chữ là sheet gốc** (`ReaderView.readerChapterListSheet`, detents `.fraction(0.88)` + `.large`, thanh kéo hệ thống) — đừng thêm lại capsule/`DragGesture` tự dựng ở header. View bên trong dựng lại mỗi lần mở; trạng thái cần sống qua các lần mở (trang đã nạp, truy vấn tìm, thứ tự) nằm ở `ReaderChapterListStore` và view đọc lại từ đó, không giữ bản sao `@State` lệch với store. `ReaderChapterListHost` + `.equatable()` vẫn bắt buộc (luật 1.3.510).
* **Bỏ khỏi kệ từ trong Reader chỉ đi `BookActionRunner.removeFromShelfOnly`** (giữ file/tiến độ, về Lịch sử) qua `ShelfToggleFlowModifier`, có hộp xác nhận. **Không bao giờ** dùng `BookDetailView.removeFromShelf` ở màn đang đọc — đường đó gọi `BookStorageManager.deleteBookAsync`, xoá hẳn truyện đang mở. Hộp xác nhận/sheet chọn bộ sưu tập gắn ở gốc view, không trong `ToolbarItem`.
* **Ba panel bôi đen (Dịch, Xoá từ rác, Copy gốc) là sheet gốc** mở ở nấc vừa nội dung + nấc toàn màn (1.3.606, 1.3.608, `ReaderView+SelectionSheets`, `fittedSheetDetent`), nền xám đậm chung cho mọi theme, view nội dung không tô nền riêng, không có nút ✕ ở tiêu đề: đừng quay lại overlay + `DragGesture`. Presentation con mở từ panel Dịch (sửa rule, cấu hình công cụ tìm, cover tra cứu) phải gắn **trong** sheet Dịch — `ReaderView` đang trình bày sheet thì không trình bày thêm được. Copy gốc: `onDismiss` là đường copy duy nhất, nút trong panel chỉ hạ cờ.
* **Chữ trên bìa (kiểu "Chỉ bìa", header danh sách chương) dùng chung `CoverCaptionStrip`** — đừng vẽ dải riêng ở màn mới. Không dùng `.ultraThinMaterial` trên ô lưới (GPU khi cuộn).
* **Icon "đã tải" của danh sách chương đổi qua `ChapterDownloadEventCenter`** (1.3.715). Kênh nhiều subscriber, mỗi subscriber một `AsyncStream` lọc theo `bookId`; đừng dùng `DownloadPresentationEventCenter` (đúng một subscriber). Nguồn phát mỗi loại **một** chỗ: truyện chữ = actor `ChapterStore` sau khi ghi DB thành công (`upsertCachedChapter`, `updateCacheMetadata` khi `isCached`, `markChaptersCached`); truyện tranh = `ComicOfflineStore.saveManifest`. Đường ghi cờ đã tải mới phải đi qua các hàm đó, không ghi thẳng `ChapterStoreDatabase`. Subscriber: `ReaderChapterListStore` (nghe suốt đời store, cả lúc sheet đóng), `ComicReaderViewModel` (qua `.task` của `ComicReaderView`, đọc lại đĩa mỗi lần chạy lại), `BookDetailTOCView`. Đánh dấu **tại chỗ** (bật `isCached` của đúng hàng / thêm vào tập chỉ số); không `reloadAllPages()`, không gán lại `loadedRowStates`, không đọc lại cả mục lục mỗi chương (nháy hàng giữ chỗ, nhảy cuộn, O(n) mỗi chương).
* **Lượt dịch bị huỷ trả chuỗi rỗng**: tokenizer trả `[]` khi `Task.isCancelled` ⇒ nơi nào ghi tên / chữ đã dịch vào cache hay state phải kiểm huỷ **sau** khi dịch xong, rồi mới ghi (1.3.1471, mục lục Reader từng mất tên chương).

## Reader definition overlay rule chip loading invariants (1.3.381)

* **Rule traces are scoped to the paragraph, not the token selection.** `openDefinitionPanel()` and `showingDefinitionSheet` trigger `refreshRuleTraces()` so chips are populated on open. `refreshDefinitionRules()` validates paragraph identity (`originalSentence == text`), not `currentDefinitionSnapshot()`. Expanding or shrinking token selection does not reload rule traces.
* **Rule updates only reload for global rules and the active book.** `QuickTranslationRuleBookStore.notifyChange(bookId:)` posts `.quickTranslationRulesDidUpdate`. Both `ReaderView` and `TTSManager` filter incoming rule notifications: reload only when `targetBookId == nil` (global) or matches the current book (`bookId` for reading, `playingBookId` for listening).

## Chapter cache ceiling and translation-only reload invariants (1.3.375)

* **A stale translation token is not a reason to reload chapter content.** `loadChapterContentFromExtension` must return early (`.memory`) when `forceRefresh == false` **and** the reader cache already holds `state == .loaded` with non-empty `originalContent`. The only remaining work in that case is re-translating from the cached raw text, which `runNavigationWorker` already does. Explicit refresh paths (`forceRefresh: true` — "Cập nhật mục lục", `reloadDisplayedChapter`) must keep fetching.
* **The chapter cache has a ceiling, and it is enforced on navigation.** `ChapterCache.queueReleaseAllNonVisible` is called from `ReaderView.applyNavigationCommit` with a ±3 window. Do not widen it back to "never evict": `handleMemoryWarning` keeps only the displayed chapter, so unbounded growth merely defers eviction to a moment the reader cannot predict. Any `queueRelease` task that removes entries must run on the main actor — `cache` is `@Observable`.
* **A memo smaller than one chapter is not a memo.** `QuickTranslationRuleEngine`'s rewrite memo must hold more entries than a chapter has paragraphs: the pipeline calls `rewrite` twice per string (once to translate, once to build spans), so a 64-entry memo thrashes inside a single chapter build.

## `ReaderView` body layering: invariants (1.3.335)

1. **`ReaderView`'s body is a chain of one-modifier-group properties, and it must stay that way.** Order, outermost first: `body` → `readerLifecycleView` → `readerDataObservationView` → `readerPresentationView` → `readerPresentationNavigationLayer` → `readerObserverLayer` → `readerSheetLayer` → `readerOverlayStack`. Never merge two layers back into one expression: a single 330-line `GeometryReader`/`ZStack`/modifier expression is what produced `error: the compiler is unable to type-check this expression in reasonable time` and a red build.
2. **New view content goes into the layer that owns its role**, not into whichever layer is nearest: overlays into the `ZStack` of `readerOverlayStack` (as a one-line call to a `@ViewBuilder` member), presentation into `readerSheetLayer` or `readerPresentationNavigationLayer`, reactions into `readerObserverLayer`, lifecycle into `readerLifecycleView`. If a layer grows past roughly 100 lines, split it rather than letting the type-checker budget decide.
3. **Anything inline in that `ZStack` longer than a couple of lines becomes a `@ViewBuilder` member taking `in geometry: GeometryProxy`.** `floatingSelectionMenuOverlay(in:)` and `junkDeleteOverlay(in:)` are the pattern; keep passing the proxy explicitly instead of capturing an outer one, because the junk-delete panel reads `geometry.safeAreaInsets.bottom`.
4. **Splitting layers must preserve modifier order exactly.** The composed tree is only identical if each extracted property re-applies its group in the original sequence (`toolbar` → 4 `sheet` → `onChange`×10 + `onReceive` → 2 `sheet` + 2 `fullScreenCover` → `background`). Reordering while splitting changes safe-area and presentation context and produces **no** compiler error.
5. **Members that only `ReaderView.swift` uses stay `private` in that file.** These layers touch `@State` that is still `private` (28 of 86 declarations), so they cannot move into a `ReaderView+*.swift` file — Swift `private` is file-scoped. Only promote a member to `internal` when it genuinely has to be called from another file.

## Chapter repository memory and cancellation invariants (1.3.114)

* `ChapterContentRepository` is the sole shared chapter-content cache and must bound normalized documents by both recency and estimated memory cost: at most 12 entries and 12 MiB. A single document larger than the cost budget bypasses shared RAM caching but is still returned to its caller and may remain persistent on disk.
* A memory warning clears only reusable repository RAM snapshots. Documents already retained by Reader/TTS, in-flight subscriber state, and persistent chapter content remain valid.
* One in-flight chapter operation may serve multiple Reader/TTS subscribers. Canceling a subscriber must resume only that waiter with `CancellationError`; the underlying operation is canceled only after its final waiter leaves. Force refresh supersedes the prior operation and cancels all of its waiters.
* Cancellation from the final waiter must propagate through persistent lookup and extension execution. Once fetched content has passed the final cancellation checkpoint and entered shared memory, its background persistence write must not be canceled by Reader dismissal.
* `TTSManager` must own fallback auto-advance work. Stop, engine/session replacement, or a newer chapter advance cancels the prior task; canceled/superseded work must not stop playback as an ordinary load failure or commit stale chapter state. If repository force-refresh supersedes only the shared load while playback itself remains active, auto-advance may reattach once to the replacement operation.
* Auto-skipping unplayable chapters is bounded (1.3.517, user decision 2026-10-12): a chapter whose load fails, whose processing fails, or that has no readable content is skipped via `TTSManager.skipFailedChapter` (`TTSManager+ChapterSkipLimit.swift`); the 5th consecutive unplayable chapter stops playback and pauses with an error toast instead of skipping on. The counter resets when `applyNextChapter` actually starts a chapter, on `startSpeaking`, and on `pause()`. `CancellationError`, superseded work and the translation-token re-route are never counted. New skip paths must go through `skipFailedChapter`, and "end of book" through `advanceOrFinishBook(after:)` — do not re-inline either.

## Reader/TTS normalized-text invariants (1.3.15)

* `ChapterTextNormalizer` is the only component allowed to canonicalize chapter newlines, remove blank lines, assign paragraph IDs, and calculate UTF-16 ranges.
* `ChapterTextLine.id` is the **raw line index and counts blank lines**, so paragraph IDs are sparse and are never array offsets: `"Một\n\nHai"` yields ids `[0, 2]`. `ParagraphItem.id` and `TTSParagraph.paragraphIndex` inherit that property; always look up by `id`. The chapter-title chunk uses `-1` on both sides.
* `ChapterTextLine.utf16Range` is computed over the string **before** blank lines are dropped, so it must not be used to slice `NormalizedChapterText.content`.
* `ChapterDocument` is created once by `ChapterContentRepository`; Reader and TTS builders must consume its normalized lines without re-splitting or re-numbering.
* TTS chunks may split a line but must retain the parent `ChapterTextLine.id`; replacement output must be non-empty before extension synthesis.
* TTS owns progress while playing. Reader snapshots are ignored during TTS ownership and all checkpoints flush through `ReadingProgressStore` off the MainActor.
* TOC navigation carries an immutable `ReaderRoute.chapterIndex`; filtering and sorting must never convert an original chapter index into a filtered-row offset.
* `ChapterContentRepository` is the only chapter-content loader: memory -> SwiftData -> extension. Non-empty normalized content read via `BookBinManager` based on `Chapter.offset`, `Chapter.length`, and `Chapter.isCached` is authoritative. The production `Chapter` model does not store the text content directly in the database.
* **Sandbox File Security**: All operations on physical files (like cover images or chapter `.bin` files) must perform security validation (`validatePathSafety(for:)`) to ensure files are located inside the application support directory, preventing path traversal attacks.
* **Atomic Database-First Deletion**: When deleting a book, the database model modifications must be committed (via `ModelContext.save()`) successfully before starting the background cleaning task of physical files on a detached background thread.
* **UserDefaults-Backed Deletion Retry**: Failed physical file deletions must be queued in a background retry queue saved in `UserDefaults` (`failed_file_deletions_queue`) and drained on app launch (`drainRetryQueue()`), with a maximum limit of 3 retries per file to prevent resource leaks.
* Reader and TTS may share chapter documents/in-flight loads, but playback/navigation sessions remain isolated by `bookId`, chapter identity, and TTS `sessionID`; a Reader for another book must never prepare or seek the active TTS session.
* Fetched chapter content enters shared memory before background persistence. Reader dismissal must flush, not cancel, pending chapter writes.

## Reader paragraph invariants (1.3.14)

* Split original chapter content before translation. Each original line, including an empty or trailing line, must produce exactly one translated line and one `ParagraphItem` with the same stable index.
* All selection and translation offsets exchanged with UIKit must use UTF-16 `NSRange` semantics.
* The definition editor must resolve `chapterIndex + paragraph id` and use `ParagraphItem.original` as its only source text; translated text may only be used to map the selected range.
* Exact stored spans take precedence. The historical sentence/token heuristic is fallback-only when span coverage is missing or invalid.

## Lưu tiến độ đọc khi app xuống nền (rules.md §5.4)

*   **Tên**: Lưu bookmark tiến độ đọc truyện khẩn cấp khi chuyển nền
*   **Loại quy tắc**: **Observed Rule**
*   **Mô tả**: View chính của trình đọc phải lắng nghe sự kiện thay đổi trạng thái của app (`scenePhase == .background`) để lưu bookmark vị trí đọc hiện tại ngay lập tức.
*   **Lý do**: Hệ điều hành iOS có thể chấm dứt ứng dụng chạy ngầm bất cứ lúc nào để giải phóng RAM, gây mất bookmark của người đọc nếu không lưu kịp thời.
*   **Ví dụ đúng**:
    ```swift
    .onChange(of: scenePhase) { _, newPhase in
        if newPhase == .background {
            viewModel?.saveProgressImmediately()
        }
    }
    ```
*   **Ví dụ sai**:
    ```swift
    .onDisappear {
        viewModel?.saveProgressImmediately()
    }
    ```

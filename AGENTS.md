# AGENTS.md

Hướng dẫn chung cho mọi AI agent; `CLAUDE.md` chỉ import file này. **Trần 12 KB** (xem "Giữ tài liệu gọn" cuối file).

## Bắt buộc đọc trước khi sửa code

Ưu tiên cao hơn hướng dẫn mặc định. Chỉ đọc đúng phần cần:

1. `Docs/CodeGraph/rules.md`: quy chuẩn chung, đọc hết.
2. `Docs/CodeGraph/rules/<phân hệ>.md`: tra mục lục đầu `rules.md`, `grep -n "^## "` rồi chỉ đọc mục khớp. Bắt buộc với phân hệ mình đụng tới.
3. `.claude/rules/<phân hệ>.md`: bảng "Ghi chú theo phân hệ" bên dưới.
4. `CHANGELOG.md` không cần đọc; `head -20 Docs/CodeGraph/CHANGELOG.md` để lấy số version, cần lịch sử thì `grep` (cả `CHANGELOG.archive.md`).

Các bước: đọc quy chuẩn → định vị code và phạm vi ảnh hưởng → sửa → tự kiểm tra → ghi `CHANGELOG.md` → chạy `check_architecture.py`.

**Điều hướng code**: dùng MCP `codegraph_explore` hoặc CLI `codegraph explore "<câu hỏi>"` (source + call paths trong một lần). Index ở `.codegraph/`; agent tự chạy `codegraph sync` khi kết quả cũ hơn code; `codegraph init` trên máy người dùng thì người dùng chạy. **Máy cloud** (`CLAUDE_CODE_REMOTE=true`) chưa có thì agent tự cài trước khi tìm / sửa code Swift, không cần hỏi (anh Bửu duyệt 2026-12-23): `export CODEGRAPH_TELEMETRY=0; npm i -g --ignore-scripts @colbymchenry/codegraph@1.6.7 && codegraph init`. Chỉ sửa tài liệu thì bỏ qua; cài lỗi thì dùng `grep`. Thiết lập máy mới: skill `codegraph-setup`.

**Thẩm quyền khi xung đột**: `rules.md` và `rules/*.md` > Source Code > `CHANGELOG.md` > tài liệu khác. Không đủ bằng chứng phân biệt chủ ý hay bug ⇒ đánh dấu `UNKNOWN` và hỏi. Đọc "Bẫy đã xác minh" trước: `rules.md` có chỗ cũ hơn code, đừng sửa code chỉ để khớp.

**Sau khi sửa**: thêm entry `[1.3.NNN] - YYYY-MM-DD` vào `Docs/CodeGraph/CHANGELOG.md` (tiêu đề trùng subject commit), chạy `python Scripts/archive_changelog.py` (không ghi tay vào file archive), và **kết thúc response bằng** `"CodeGraph updated."` hoặc `"No CodeGraph update required."`.

## Lệnh, build & CI

App iOS, dùng XcodeGen (`.xcodeproj` sinh từ `project.yml`, không commit).

```bash
xcodegen generate                     # sau khi thêm / xoá / đổi tên file Swift
xcodebuild build -project FreeBook.xcodeproj -scheme FreeBook -destination 'platform=iOS Simulator,name=iPhone 15'
python Scripts/check_architecture.py  # gate kiến trúc, chạy được mọi nền tảng, exit 0 = pass
```

- Build chỉ chạy trên macOS; không build được thì nói rõ, đừng báo "đã kiểm chứng". Build local chạy `Scripts/ci/build_audiocpp_ios.sh` trước `xcodegen`.
- **CI không phải test gate**: `build-ipa.yml` chỉ archive, đóng IPA, gửi Telegram; chỉ trigger khi đổi `Sources/**`, `project.yml`, `Vendor/vtts/**` hoặc file kiểm vtts trong `Scripts/ci/`. CI xanh = biên dịch được, không phải đúng.
- Đừng bật lại WMO / dSYM cho Release nếu anh Bửu không yêu cầu.
- Version app = số bản đầu CHANGELOG; quên thêm entry thì version không đổi.
- Chi tiết CI / phát hành: `.claude/rules/ci-release.md`.
- **Dữ liệu app tải về** chỉ thêm vào kho Hugging Face `raikiri1498/TangCongCacData` và khai URL / revision / SHA trong `Sources/Resources/data-urls.json`, không viết URL trong code (`.claude/rules/app-data.md`).
- Google Cloud TTS đã gỡ, đừng thêm lại.
- Theo dõi CI: `bash Scripts/ci/watch_ci.sh`, không tự poll.

## Kỷ luật kiến trúc

`check_architecture.py` quét `Sources/`:

| Luật | Nội dung |
|---|---|
| `FILE_SIZE_LIMIT` / `NEW_FILE_TOO_LARGE` | file Swift mới ≤ 400 dòng; file legacy theo baseline, chỉ được giảm |
| `MULTI_PRIMARY_TYPES` | đúng 1 type chính top level mỗi file |
| `VIEW_SWIFTDATA_MUTATION` | `Views/**` không `modelContext.insert/delete/save`; 6 view lớn còn cấm gán thuộc tính `@Model` và bỏ qua `Result` của coordinator |
| `SERVICE_TOAST_COUPLING` | `Services/**` không gọi `ToastManager.shared` |
| `SERVICE_SWIFTUI_IMPORT` | `Services/**` không `import SwiftUI` (trừ `*WebViewLoader.swift`) |
| `WHITE_TINT_FILL` | `Views/**` không tô nền đặc `Color.accentColor` (mờ < 50% được), không `.borderedProminent` thiếu `.tint(<màu cố định khác trắng>)`; nút đặc dùng `.buttonStyle(.appFilled)` |

- Miễn trừ ở `Scripts/architecture_allowlist.json` (fail-closed, entry hết hạn là FAIL; không miễn trừ cho luật View-SwiftData và Service-Toast). Không nới baseline nếu người dùng không yêu cầu.
- Chạy trước và sau khi sửa; chỉ chịu trách nhiệm violation mới. Nó là tool local, không nằm trong CI.
- **`[PASS]` không phải bằng chứng**: bộ lọc string literal ăn cả code thật khi gặp string interpolation (đã lọt `try? modelContext.save()` ở `ShelfView`, `BookDetailView`). Vẫn phải đọc code.

## Ghi chú theo phân hệ (nạp lười)

Phụ thuộc: Views → ViewModel/Coordinator → Services/Repositories → Models. File trong `.claude/rules/` Claude Code tự nạp theo `paths:`; agent khác phải tự đọc trước khi sửa.

| File | Phân hệ |
|---|---|
| `storage.md` | Bootstrap, SwiftData, thư mục dữ liệu, Dung lượng, Dọn rác, bìa |
| `reader-text-pipeline.md` | Chuẩn hoá → đoạn → chunk → highlight, bridge UIKit |
| `tts.md`, `tts-vieneu.md`, `tts-vtts.md` | TTS chung, VieNeu, vtts |
| `translation.md` | VietPhrase, phồn → giản, rule dịch nhanh |
| `name-filter.md`, `name-filter-engine.md` | Lọc name: danh sách / màn, bộ lọc |
| `extensions-js.md` | `JSExecutor`, fetch / browser ẩn, lỗi tiện ích |
| `comic-video.md` | Loại nội dung, router, comic, video, phụ đề |
| `audio-playlist.md` | Âm thanh, màn khoá, playlist |
| `floating-pills.md` | Đĩa nghe, hub, nút trình duyệt, overlay sheet |
| `browser.md` | Trình duyệt người dùng |
| `books-sources.md` | Mở lại mục gần nhất, Đổi nguồn, gắn lại nguồn |
| `network-dns.md` | DoH, relay, proxy |
| `reader-ai.md`, `legado.md` | Trỏ sang quy chuẩn |
| `ui-conventions.md` | Chuẩn UI, bắt buộc đọc trước khi sửa `Views/**` |
| `ci-release.md`, `app-data.md`, `diagnostics.md` | CI / phát hành, dữ liệu tải về, log / fd |

Bẫy dùng chung nhiều phân hệ:

- `ChapterStoreConfiguration.enableSwiftDataTOCWrite = false` ⇒ `Book.chapters` rỗng ở production; mục lục nằm ở `chapters/chapter_store.sqlite`.
- Không có `VersionedSchema` / `SchemaMigrationPlan`: đổi shape `@Model` là việc nguy hiểm.
- Mở reader / màn xem / nghe đi qua `BookContentDestination` / `ContentDetailRouter`, đừng gọi `ReaderView(` trực tiếp.
- `Book.currentChapterPage`: chỉ số đoạn (chữ), chỉ số ảnh (comic), giây (video, âm thanh).
- Kho dữ liệu mới ⇒ khai `StorageUsageCategory` / luật Dọn rác; theo `bookId` thì cả `copyBookScopedSettings` / `removeBookScopedSettings`.

## Ràng buộc runtime

- **Logging**: chỉ `AppLogger.shared.log(...)`, không `print`, không log secret / nội dung chương. Công tắc tắt mỗi lần mở app; dòng chứa `❌` luôn ghi nên log lỗi phải có `❌`, dòng thường không được gắn; `logAlways` chỉ cho chẩn đoán fd. Log file là kênh debug duy nhất. Lỗi cạn fd / `[FD]` ⇒ đọc `diagnostics.md` trước.
- **SwiftData**: không predicate lọc chuỗi trong `@Query` (lỗi iOS 17); tác vụ nền tạo `ModelContext` riêng. Ghi qua `BookTransactionCoordinator` + Command DTO; View chỉ `@Query` đọc.
- **Tiện ích & kho**: đọc qua `ExtensionLibraryRepository`, ghi qua `ExtensionTransactionCoordinator`; `Extension` là struct (bản chụp), sau khi ghi tra lại theo `packageId`.
- **Toast từ tầng nền**: phát event qua các `…PresentationEventCenter`, `AppLaunchRootView` là subscriber duy nhất qua `events()` (mỗi vòng nghe một stream, `PresentationEventChannel`).
- **Không chặn Main** bằng `DispatchSemaphore` khi chờ `WKWebView`; dùng `withCheckedContinuation`.
- **Tiến độ đọc**: lưu khi lệch ≥ 3 đoạn, debounce 3 giây; lưu ngay khi `scenePhase == .background`, không hook `.onDisappear`.
- **Huỷ vs flush**: nội dung chương đã qua checkpoint cancel cuối thì không cancel lệnh ghi nền; Reader dismiss thì flush. Load nhiều subscriber: cancel một chỉ resume waiter đó; task gốc dừng khi waiter cuối rời. `CancellationError` không ghi trạng thái lỗi, không tính synthesis failure.
- **Xoá sách**: chỉ qua `BookStorageManager`; `save()` xong mới xoá file; thao tác file qua `validatePathSafety(for:)`; xoá lỗi vào `failed_file_deletions_queue` (retry 3 lần lúc khởi động).

## Đặt tên & cấu trúc

- "Extensions" có 4 nghĩa: `Services/Extensions/` (plugin JS), `Views/Extensions/` (màn quản lý), `*/Extensions/` khác (extension Swift), `struct Extension` (bản ghi tiện ích). Đọc path.
- Tách `X+Feature.swift` để giữ god-object dưới baseline; thêm code vào type lớn thì thêm ở file `+`.
- Chỉ 5 ViewModel thật (`ReaderViewModel`, `FloatingWidgetViewModel`, `FloatingHubViewModel`, `ComicReaderViewModel`, `VideoPlayerController`), đặt cạnh view; màn khác dùng `@State` + projection reader.
- View không observe trực tiếp `TTSManager`, dùng projection reader; `ReaderTTSStateReader.scope(to: bookId)` để snapshot sách khác inactive.
- NotificationCenter dùng nhiều string trần (`"openCurrentlyPlayingReader"`, `"navigateReaderToPlayingChapter"`, `"ttsDidAdvanceToNextChapter"`, `"sourceChangedNavigateToShelf"`, `"extensionDidUpdate"`): đổi tên phải grep cả hai đầu. Signalling mới dùng `AsyncStream` event center.
- Comment, chuỗi lỗi, log viết tiếng Việt; tên type / member tiếng Anh; comment kiến trúc mới tiếng Anh. Theo file đang sửa.
- Nội dung nhạy cảm chỉ ghi "NSFW" hoặc "nội dung nhạy cảm", không "18+". Ngoại lệ: từ khoá trong `ExtensionNsfwClassifier`, dữ liệu mẫu thẻ tiện ích, emoji đầu dòng log, CHANGELOG cũ, nhãn góc icon `ExtensionNsfwBadge` ghi "18+" (anh Bửu 1.3.1281).

## Tests

**Coi `Tests/` như không tồn tại**: không tạo, sửa, chạy, đọc; không dùng làm bằng chứng; không báo "test pass". Xác minh bằng đọc code, build (macOS), `check_architecture.py`. Chặt hơn mục "Test Layer Removed" của `rules.md`.

## Bẫy đã xác minh

Ở các điểm này đánh dấu `UNKNOWN` và hỏi, không sửa code để khớp `rules.md`:

1. `check_architecture.py` không phải build gate (đã bỏ khỏi CI theo quyết định maintainer).
2. `ReaderParagraphBuilder` và `TTSParagraphBuilder.build(from:)` chỉ test dùng. Production dựng đoạn ở `ReaderViewModel+Translation.swift` và chunk qua `TTSBackgroundProcessor` → `buildFromEntries`. Sửa logic dựng đoạn phải sửa **cả hai bản**.
3. `ReaderRoute` khai ở `BookDetailView.swift`, `ShelfReaderRoute` ở `ShelfView.swift`; không có `ReaderRoute.swift`.
4. `ReaderSelectionCoordinator` chỉ tra Hán-Việt và format hoa / thường, không liên quan selection.
5. `codegraph_callers` bỏ sót lời gọi tĩnh qua tên type và qua biến optional; trước khi xoá / đổi chữ ký phải grep toàn `Sources/`.

## Giữ tài liệu gọn

- Trần: `AGENTS.md` 12 KB, `Docs/CodeGraph/rules.md` 25 KB (`wc -c`). Muốn thêm mà chạm trần thì gọn phần cũ trước.
- Chỉ ghi thêm khi gặp **bẫy mới** hoặc anh Bửu đặt **quy tắc mới**, không ghi sau mỗi lần sửa code. Không mô tả code đang làm gì, không liệt kê file, không nhật ký (đã có code và git).
- Ghi chú của một phân hệ thêm vào đúng file `.claude/rules/` hoặc `rules/`, không thêm vào đây.

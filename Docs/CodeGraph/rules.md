# Hướng dẫn Quy định Lập trình (Coding & Architecture Rules)

Phần chung, **bắt buộc đọc** trước khi sửa code. Quy chuẩn phân hệ ở `Docs/CodeGraph/rules/*.md`, thẩm quyền ngang file này: trước khi sửa một phân hệ, tra bảng rồi `grep -n "^## "` và đọc mục khớp. **Trần 25 KB.**

## Mục lục quy chuẩn theo phân hệ

| File | Phạm vi |
|---|---|
| `rules/code-patterns.md` | Thêm `Task` nền, cache, `@State` lấy từ giá trị đã lưu, modal / cửa sổ nổi, nhập – ghi đè file, tách `X+Feature.swift`, xử lý bàn phím |
| `rules/reader.md` | `Sources/Views/Reader/**` (trừ `AI/`), `Sources/Services/ChapterText/**` |
| `rules/reader-ai.md` | `Sources/Services/AI/**`, `Sources/Views/Reader/AI/**` |
| `rules/translation.md` | `Sources/Services/Translation/**`, `Sources/Views/Dictionary/**` |
| `rules/tts-playback.md` | `Sources/Services/TTS/**`, `Sources/Views/TTSWidget/**`; cả nạp trước / tải chương kế trong Reader |
| `rules/tts-vieneu.md` | `Sources/Services/TTS/VieNeu*/**`, màn giọng VieNeu |
| `rules/tts-transliteration.md` | Phiên âm từ ngoại, espeak, từ điển phiên âm |
| `rules/extensions.md` | `Sources/Services/Extensions/**`, `Sources/Models/Extensions/**`, `Sources/Views/Extensions/**` |
| `rules/legado.md` | `Sources/Services/LegadoSource/**` |
| `rules/video.md` | `Sources/Services/Video/**`, `Sources/Services/Download/**` phần video |
| `rules/floating-ui.md` | `Sources/Views/FloatingHub/**`, `MediaDisc/**`; đọc kèm luật 25, 26 ở `code-patterns.md` |
| `rules/books.md` | Bộ sưu tập, `BookCollectionCoordinator` |
| `rules/ui.md` | Header / toolbar / icon (§5.4), màu nhấn: đọc khi sửa `Sources/Views/**` |

## Normative Architecture Rules

* **Physical File Line Limit**: New Swift files created during refactoring must stay <= 400 physical lines. Legacy files exceeding 400 lines are tracked in `Scripts/architecture_allowlist.json` and must ratchet downward.
* **One Primary Type Per File**: Each Swift file must declare exactly one primary type (class, struct, enum, or actor).
* **Write Coordinators**: SwiftUI Views must not perform direct `modelContext` write mutations (`insert`, `delete`, `save`). All write transactions are owned by domain transaction coordinators accepting immutable Command DTOs/IDs: `BookTransactionCoordinator` (SwiftData) and `ExtensionTransactionCoordinator` (the JSON extension store — no `ModelContext` since 1.3.529).
* **Services Layer Boundaries**: `Sources/Services/` must not import `SwiftUI` and must not invoke `ToastManager.shared` directly. The `SERVICE_SWIFTUI_IMPORT` check exempts only files whose name ends with `WebViewLoader.swift` (currently `WebViewLoader.swift` and `VisibleWebViewLoader.swift`); as of this revision no Services file imports SwiftUI at all, so the exemption is a standing allowance rather than an active carve-out.
* **Presentation Event Center**: UI presentation events (toasts) emitted by background services use thread-safe `AsyncStream` event centers (`TTSPresentationEventCenter`, `DownloadPresentationEventCenter`) with `AppLaunchRootView` as the sole UI presentation subscriber.
* **Tappable toast (1.3.748)**: `ToastUIWindow` sits at `.alert` level over the whole screen, so it passes every touch through. Only a toast shown with `ToastManager.show(..., onTap:)` accepts touches, and only inside the pill frame measured into `ToastManager.tappableFrame` (`GeometryReader`; `onGeometryChange` is iOS 18+ and the deployment target is 17). Never return `super.hitTest` unconditionally — that swallows every tap in the app for 3 seconds. A tap hides the toast first, then runs the action; every `show()` replaces the previous `onTap`, and hiding clears it. A View that awaits a service result (e.g. the launch extension-update check in `MainTabView`) toasts directly; an event center is only for background work that finishes with nobody waiting.
* **JS Extension Runtime Boundaries**: Extraction operations use short-lived `JSExecutor` instances; only `ExtTTSRuntime` may persist a long-lived runtime. All extension calls must preserve `execute(...)`, `runAsync`, global API injections (`Html`, `Engine`, `Response`, `fetch`), and root vs `src/` script path resolution.
* **Logging and Observability**: Log via `AppLogger.shared` with structured tags; do not use raw `print`. Never log secrets, full chapter payloads, or sensitive user data.
* **Security**: Enforce `validatePathSafety(for:)` on all physical file operations. Validate external URLs and input data at extension boundaries. Never expose API keys.
* **Test Layer Removed (1.3.235)**: không tạo lại `Tests/` hay target test khi người dùng chưa yêu cầu rõ; không viện dẫn test làm bằng chứng.
* **UI Views & Event Handlers**: View không file I/O, không ghi SwiftData; `@Query` chỉ để đọc; hành động người dùng gửi Command DTO tới Coordinator.
* **Thư mục**: code mới đặt trong `Sources/App`, `Common`, `Models`, `Services`, `Views`; phụ thuộc Views → ViewModel/Coordinator → Services/Repositories → Models.
* **Code Placement Naming Matrix**:
  - `View`: SwiftUI visual interface element under `Sources/Views/`
  - `ViewModel`: `@MainActor` state model binding View to Services/Coordinators
  - `Coordinator`: Domain transaction or flow manager handling multi-step processes or persistence
  - `Repository`: Single source of truth data access layer for domain entities
  - `Store`: Specialized low-level persistence engine (e.g., `ChapterStore`, `ReadingProgressStore`)
  - `Service`: Core business logic or platform interface under `Sources/Services/`
  - `Engine`: Low-level execution engine (e.g., `JSExecutor`, `ONNXPiperEngine`)
  - `Adapter`: Platform or framework bridge layer
  - `Worker`: Background unit of work actor/task (e.g., `BackgroundPagingWorker`)
  - `DTO` / `Command`: Immutable value types representing transactions or payloads
  - `Snapshot`: Immutable thread-safe copy of entity state for cross-isolation transport
  - `Mapper` / `Formatter`: Pure functional converter between models or text formatting

## 1. Thứ tự Ưu tiên Thẩm quyền

Khi xung đột: (1) `rules.md` và `rules/*.md` (đặc tả đã duyệt, trừ khi người dùng / maintainer đổi), (2) Source Code, (3) `CHANGELOG.md`, (4) tài liệu khác. Thứ tự này chỉ để xử lý xung đột, không phải quy trình phát triển.

Phát hiện sai lệch:
* Xác minh là chủ ý thiết kế mới hay lỗi.
* Lỗi ⇒ sửa code theo quy chuẩn. Quy tắc cũ / kiến trúc đổi ⇒ cập nhật quy chuẩn trước, rồi đồng bộ code nếu cần.
* Người dùng yêu cầu đổi (có sửa code) ⇒ sửa code, đánh giá quy chuẩn có đổi không (có thì sửa), ghi CHANGELOG.
* Không đủ bằng chứng ⇒ đánh dấu **UNKNOWN** và hỏi, không tự suy đoán. Tuyệt đối không sửa code chỉ để khớp quy chuẩn khi chưa xác minh quy chuẩn còn hiệu lực.

## 2. Quy tắc Bảo trì tài liệu

* Chỉ ghi thêm khi gặp bẫy mới hoặc người dùng đặt quy tắc mới. Không mô tả code đang làm gì, không liệt kê file, không nhật ký.
* Quy tắc của phân hệ ghi vào file con trong `rules/` (file mới thì thêm vào bảng trên); chỉ quy tắc cho **mọi** phân hệ mới ghi vào đây.
* Trần `rules.md` 25 KB, `AGENTS.md` 12 KB; chạm trần thì gọn phần cũ trước.
* Đổi tên / dời / xoá file Swift: sửa đường dẫn trong `rules.md` và `rules/*.md` nếu có nhắc tới.

## 3. Khi nào phải soát lại tài liệu

Thêm / xoá / dời file Swift; đổi Public API của Manager, Service, ViewModel; đổi Protocol hay `@Model`; đổi phụ thuộc, máy trạng thái, sở hữu, điều hướng, Audio / TTS Pipeline ⇒ kiểm tra quy tắc liên quan còn đúng không và ghi `CHANGELOG.md`.

## 5. Các Quy định Lập trình chi tiết

### 5.1. SwiftData
Không lọc chuỗi bằng predicate trong `@Query` (bộ dịch SQLite của SwiftData iOS 17 lỗi); query hết rồi lọc trên RAM bằng computed property.

### 5.2. Architecture
Manager / Service không import `SwiftUI`, không giữ tham chiếu View.

### 5.3. Concurrency
Ghi SwiftData trong tác vụ nền phải tạo `ModelContext` mới từ `ModelContainer`, không dùng chung context MainActor.

### 5.4. SwiftUI
Chuẩn header / icon / hitbox và cấm tô nền đặc bằng màu nhấn: `rules/ui.md`. Lưu tiến độ đọc khi `scenePhase == .background`, không dùng `.onDisappear`.

### 5.5. Không chặn Main Thread khi chờ WebView
Không dùng `DispatchSemaphore` chờ `WKWebView` (bypass Cloudflare, web động): deadlock vĩnh viễn. Dùng `withCheckedContinuation`.

### 5.6 – 5.7. TTS và Extension
Cửa sổ trượt prefetch audio, lịch TTS remote, năng lượng NghiTTS: `rules/tts-playback.md`. Vòng đời `JSExecutor`, lưu `downloadUrl`: `rules/extensions.md`.

### 5.8. Memory
Callback âm thanh ngầm (schedule buffer…) dùng `[weak self]` để không giữ chặt `TTSManager` / ViewModel.

### 5.9. Logging
* Chỉ `AppLogger` (không `print` trực tiếp, không dựa vào Xcode Console: app chạy qua LiveContainer trên máy thật). Exception của JS engine phải được log.
* Công tắc log tắt mỗi lần khởi chạy. Dòng chứa `❌` luôn ghi: log lỗi mới phải có `❌`, dòng thường không được gắn. `AppLogger.logAlways` chỉ cho chẩn đoán fd, code khác không được dùng.
* Chi tiết nơi lưu log, ngoại lệ, fd: `.claude/rules/diagnostics.md`.

### 5.10. Performance
Lưu tiến độ đọc xuống DB khi lệch ≥ 3 đoạn, trì hoãn 3 giây.

## 6. Chính sách chất lượng code

### 6.1. Biên dịch & Concurrency
* Giữ dự án biên dịch được: không thiếu ký hiệu, không vi phạm `@MainActor` isolation, không sai luồng SwiftData, không retain cycle.
* Phân tích tĩnh không chứng minh được một quan hệ / đường gọi (callback, dynamic dispatch, event) ⇒ ghi `UNKNOWN` / `PARTIAL` kèm lý do, không suy đoán.

### 6.2. Validation
Chạy `python Scripts/check_architecture.py` trước và sau khi sửa.

### 6.3. Kiến trúc & hiệu năng
* Tái sử dụng Manager / Service / ViewModel sẵn có; không tự dựng kiến trúc song song khi người dùng không yêu cầu.
* Tránh fetch SwiftData dư thừa, ưu tiên cache RAM (`ChapterCache`, `bookDicts`).
* Huỷ `Task` ngầm và gỡ observer `NotificationCenter` khi View / ViewModel deinit.
* Quy tắc phát audio (`AVAudioEngine`, NghiTTS, ngắt đoạn): `rules/tts-playback.md`.

## 7. Checklist trước khi báo hoàn thành

- [ ] **Compile**: không vi phạm Actor isolation, không lỗi threading SwiftData?
- [ ] **Architecture**: tái sử dụng component cũ, không trùng logic?
- [ ] **Extension**: giữ tương thích ngược, không đổi API tiện ích khi không được yêu cầu?
- [ ] **TTS & Audio**: dọn `preloadedData` / `preloadedDurations` đúng cửa sổ trượt của engine, không retain cycle?
- [ ] **UI**: header / toolbar đúng `rules/ui.md`?
- [ ] **Validation**: `check_architecture.py` không thêm violation; đã ghi `CHANGELOG.md`; đã đọc file con khớp phần sửa?

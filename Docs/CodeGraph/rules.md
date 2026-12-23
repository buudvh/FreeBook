# Hướng dẫn Quy định Lập trình (Coding & Architecture Rules)

Phần chung, **bắt buộc đọc** trước khi sửa code. Quy chuẩn riêng từng phân hệ nằm ở `Docs/CodeGraph/rules/*.md` và có thẩm quyền ngang file này: **trước khi sửa một phân hệ, tra bảng dưới rồi đọc những mục khớp**, không đọc hết. Không chắc mục nào khớp thì grep tên type / tính năng trong `Docs/CodeGraph/rules/`.

## Mục lục quy chuẩn theo phân hệ

**`rules/code-patterns.md`** — Thêm `Task` nền, cache, `@State` lấy từ giá trị đã lưu, modal / cửa sổ nổi, nhập – ghi đè file, tách `X+Feature.swift`, xử lý bàn phím
- 1.3.479 — luật 27 (cache hiển thị không được làm nguồn ghi), luật 28 (tra từ điển không copy cả chuỗi), luật 29 (JS bridge chặn pool, không chặn main)
- 1.3.473 — luật 25 (cửa sổ nổi có `hitTest` riêng phải nhường đường cho view controller được trình bày) và luật 26 (mọi đường đóng modal phải hạ cờ trạng thái)
- 1.3.472 — luật 23 (`Task` nền phải thuộc service giữ trạng thái) và luật 24 (observer kết quả ở nơi luôn sống)
- 1.3.469 — một luật mới (trạng thái tiến trình phải trả về `nil`)
- 1.3.464 — hai quy chuẩn rút ra — *một đường ghi chung, có sao lưu; màn so khớp tự đọc nguồn sự thật*
- 1.3.462 — quy chuẩn rút ra (từ điển phiên âm: hai nguồn, phiên âm lại, luồng nhập) — *`init` với `@State private`, meta JSON, sao lưu trước khi ghi đè, security-scoped resource*
- 1.3.455 — quy chuẩn rút ra (sửa luồng nhân bản giọng) — *trạng thái nạp một lần, closure tiến trình `@Sendable`, `DocumentPickerPresenter`, nút khoá phải nói lý do*
- 1.3.446 — quy chuẩn rút ra — *`private` theo file, tham số mặc định, sát trần 400 dòng, file riêng truyện*
- 1.3.444 — quy chuẩn rút ra — *màn thử đi cùng đường thật, đọc đúng khoá engine, ghép WAV*
- Đo Lường Mù Là Rủi Ro, Không Phải Chi Tiết Nhỏ (1.3.436)
- Tắt bàn phím là hành vi toàn app, có đúng một chủ (1.3.266)

**`rules/reader.md`** — `Sources/Views/Reader/**` (trừ `AI/`), `Sources/Services/ChapterText/**`
- Danh sách chương Reader, panel bôi đen & nút kệ trong Reader (1.3.604, 1.3.606)
- Reader definition overlay rule chip loading invariants (1.3.381)
- Chapter cache ceiling and translation-only reload invariants (1.3.375)
- `ReaderView` body layering: invariants (1.3.335)
- Chapter repository memory and cancellation invariants (1.3.114)
- Reader/TTS normalized-text invariants (1.3.15)
- Reader paragraph invariants (1.3.14)

**`rules/reader-ai.md`** — `Sources/Services/AI/**`, `Sources/Views/Reader/AI/**`
- 1.3.468 — hai luật mới (prompt đã lưu phải di trú; bộ bóc tách chỉ một định dạng)
- Reader AI FullScreen & Background Session Invariants (1.3.397)
- Gemini Web provider invariants (1.3.505)
- Google AI Mode provider invariants (1.3.609)
- ChatGPT Web provider invariants (1.3.971)
- Gemini Web guest mode invariants (1.3.977)
- Reader AI Agent Harness invariants (1.3.385)

**`rules/translation.md`** — `Sources/Services/Translation/**`, `Sources/Views/Dictionary/**`
- 1.3.480 — luật 30 (tra cache dịch trước khi dựng `TranslationReadContext`)
- Translation snapshot, mutation and refresh invariants (1.3.354)
- Hot-path invariants on the translation pipeline (1.3.339)
- Rule-priority configuration: invariants (1.3.338)
- Punctuation normalisation position, espeak off the main thread, caret plumbing: invariants (1.3.336)
- Một nguồn duy nhất cho file riêng truyện; tắt rule bằng file theo phạm vi (1.3.274)

**`rules/tts-playback.md`** — `Sources/Services/TTS/**`, `Sources/Views/TTSWidget/**`; cả nạp trước / tải chương kế trong Reader
- 1.3.465 — hai luật mới (tốc độ tổng hợp & khoá cache)
- `prefetchDelayMs` và `chunkLength` — Hai Câu Hỏi Người Dùng Hay Đặt (1.3.435)
- TTS Local-Engine Playback Invariants (1.3.435)
- TTS Engine Routing Invariants (1.3.434)
- Batched next-chapter prefix, per-chapter download, rule tracing inside the Dịch panel: invariants (1.3.334)
- Batched Google TTS prefetch: invariants (1.3.332)
- Ext TTS script cache, icon cache, repo refresh: invariants (1.3.330)
- TTS preparing highlight color invariant (1.3.278)
- TTS widget (1.3.277; chỉ còn một kiểu từ 1.3.859)
- TTS preparing highlight invariants (1.3.276)
- Next-chapter prefix audio invariants (1.3.234)
- Thermal State Invariants (Phase 0.1)
- NghiTTS safeCachedTimeSeconds prefetch and contiguous scheduler invariants (1.3.116)
- TTS presentation energy invariants (1.3.112)
- TTS highlight coordinate invariants (1.3.81, supersedes 1.3.80)
- 5.7.1. Remote TTS Scheduling Rules
- 5.7.2. NghiTTS Energy Rules

**`rules/tts-vieneu.md`** — `Sources/Services/TTS/VieNeu*/**`, màn giọng VieNeu
- 1.3.456 — ba luật mới — *giọng clone, làm mới `@State` ở `.onAppear`, hằng số model*
- 1.3.453 — quy chuẩn rút ra (nhân bản giọng VieNeu)
- Rules UI Pin & Mặc Định VieNeu (1.3.442)
- Rules Pre-schedule, Pin & Log (1.3.441)
- Rules Nạp Trước & Generation (1.3.440)
- Rules Số, Đệm Nóng & Tốc Độ (1.3.439)
- Nạp Trước Đồng Thời Cho VieNeu + Safe-Window 150 ms (1.3.438)
- VieNeu Boundary Pause & Per-Engine UI State (1.3.436)
- `sea_g2p.bin` Format Invariants (1.3.421)
- VieNeu-TTS ONNX Bridge Invariants (1.3.419, bổ sung 1.3.420)

**`rules/tts-transliteration.md`** — Phiên âm từ ngoại, espeak, từ điển phiên âm
- Supersedes: transliteration verification no longer lives in the app (1.3.328)
- TTS transliteration: no-drop invariants (1.3.291)
- TTS transliteration invariants (1.3.290)

**`rules/extensions.md`** — `Sources/Services/Extensions/**`, `Sources/Models/Extensions/**`, `Sources/Views/Extensions/**`
- Extension origin and editor-run invariants (1.3.351)
- Extension store invariants (1.3.529)
- Danh tính `packageId` của đường cài tiện ích (1.3.325, rút gọn 1.3.1264)
- Quy chuẩn cho trace debug extension (1.3.302)
- 4.2. JavaScript Core Runtime & JS Extensions Integration

**`rules/legado.md`** — `Sources/Services/LegadoSource/**`
- Nguồn Legado (1.3.562–1.3.572)

**`rules/video.md`** — `Sources/Services/Video/**`, `Sources/Services/Download/**` phần video
- Tải video offline (1.3.592)

**`rules/floating-ui.md`** — `Sources/Views/FloatingHub/**`, `MediaDisc/**`; đọc kèm luật 25, 26 ở `code-patterns.md`
- Nút hub nổi (1.3.524)

**`rules/books.md`** — Bộ sưu tập, `BookCollectionCoordinator`
- Book collections: invariants (1.3.328)

## Normative Architecture Rules (Refactor v4.1/v4.2/v5.0)

* **Physical File Line Limit**: New Swift files created during refactoring must stay <= 400 physical lines. Legacy files exceeding 400 lines are tracked in `Scripts/architecture_allowlist.json` and must ratchet downward.
* **One Primary Type Per File**: Each Swift file must declare exactly one primary type (class, struct, enum, or actor).
* **Write Coordinators**: SwiftUI Views must not perform direct `modelContext` write mutations (`insert`, `delete`, `save`). All write transactions are owned by domain transaction coordinators accepting immutable Command DTOs/IDs: `BookTransactionCoordinator` (SwiftData) and `ExtensionTransactionCoordinator` (the JSON extension store — no `ModelContext` since 1.3.529).
* **Services Layer Boundaries**: `Sources/Services/` must not import `SwiftUI` and must not invoke `ToastManager.shared` directly. The `SERVICE_SWIFTUI_IMPORT` check exempts only files whose name ends with `WebViewLoader.swift` (currently `WebViewLoader.swift` and `VisibleWebViewLoader.swift`); as of this revision no Services file imports SwiftUI at all, so the exemption is a standing allowance rather than an active carve-out.
* **Presentation Event Center**: UI presentation events (toasts) emitted by background services use thread-safe `AsyncStream` event centers (`TTSPresentationEventCenter`, `DownloadPresentationEventCenter`) with `AppLaunchRootView` as the sole UI presentation subscriber.
* **Tappable toast (1.3.748)**: `ToastUIWindow` sits at `.alert` level over the whole screen, so it passes every touch through. Only a toast shown with `ToastManager.show(..., onTap:)` accepts touches, and only inside the pill frame measured into `ToastManager.tappableFrame` (`GeometryReader`; `onGeometryChange` is iOS 18+ and the deployment target is 17). Never return `super.hitTest` unconditionally — that swallows every tap in the app for 3 seconds. A tap hides the toast first, then runs the action; every `show()` replaces the previous `onTap`, and hiding clears it. A View that awaits a service result (e.g. the launch extension-update check in `MainTabView`) toasts directly; an event center is only for background work that finishes with nobody waiting.
* **JS Extension Runtime Boundaries**: Extraction operations use short-lived `JSExecutor` instances; only `ExtTTSRuntime` may persist a long-lived runtime. All extension calls must preserve `execute(...)`, `runAsync`, global API injections (`Html`, `Engine`, `Response`, `fetch`), and root vs `src/` script path resolution.
* **Logging and Observability**: Log via `AppLogger.shared` with structured tags; do not use raw `print`. Never log secrets, full chapter payloads, or sensitive user data.
* **Security**: Enforce `validatePathSafety(for:)` on all physical file operations. Validate external URLs and input data at extension boundaries. Never expose API keys.
* **Test Layer Removed (1.3.235, user-directed)**: tầng test không còn tồn tại — `Tests/` và target `FreeBookTests` đã bị xoá khỏi repo và `project.yml`. Không tạo lại thư mục `Tests/` hay target test khi người dùng chưa yêu cầu rõ ràng. Xác minh tính đúng dựa trên đọc code, build trên macOS và hai script tĩnh (`validate_links.py`, `check_architecture.py`); không được viện dẫn test làm bằng chứng.
* **UI Views & Event Handlers**: SwiftUI Views must perform zero direct file I/O or SwiftData mutations. `@Query` reads are permitted for reactive presentation only; user actions must dispatch command DTOs to Coordinators.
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

* **Add-Code Checklist**:
  1. Primary directory placement: `Sources/App`, `Sources/Common`, `Sources/Models`, `Sources/Services`, `Sources/Views`.
  2. Dependencies: Views -> ViewModel/Coordinator -> Services/Repositories -> Models. Views MUST NOT import SwiftData or perform direct `modelContext` write mutations.
  3. Physical Line Limit: Max 400 lines for new files; legacy allowlisted files must ratchet down.
  4. Exactly 1 primary type per file.
  5. Services must not import SwiftUI (exemption matches file names ending `WebViewLoader.swift`) or invoke ToastManager.shared.
  6. Không tạo lại `Tests/` hay target test (tầng test đã bị xoá ở 1.3.235).
  7. Quy chuẩn đổi thì sửa đúng file trong `rules/`, rồi ghi `CHANGELOG.md`.

## 1. Thứ tự Ưu tiên Thẩm quyền (Priority of Authority / Source of Truth Hierarchy)

Thứ tự ưu tiên thẩm quyền của tài liệu và mã nguồn khi xảy ra xung đột thông tin được định nghĩa theo cấp bậc sau:
1.  **`Docs/CodeGraph/rules.md`** và các file con **`Docs/CodeGraph/rules/*.md`** (Normative Specification / The current approved technical specification. Unless explicitly changed by the user or project maintainers, AI must treat it as the authoritative technical standard).
2.  **`Source Code`** (Actual Implementation / Triển khai thực tế - những gì code đang thực thi).
3.  **`CHANGELOG.md`** (Audit trail / Lịch sử thay đổi theo version).
4.  **Các tài liệu khác** (Other documentation).

> [!NOTE]
> **This authority order is only used to resolve conflicts between artifacts. It does not define the normal development workflow.**
> *(Thứ tự ưu tiên thẩm quyền này chỉ được sử dụng khi xảy ra xung đột giữa các tài liệu hoặc mã nguồn. Nó không định nghĩa hay thay thế quy trình phát triển thông thường).*

*   **Bản chất**: `rules.md` là tài liệu quy phạm (những gì dự án cần tuân thủ); các file con trong `rules/` ngang hàng với nó.
*   **Quy trình xử lý sai lệch (Deviation Handling)**: AI phải thực hiện quy trình sau khi phát hiện sự sai lệch:
    *   **Xác minh**: Kiểm tra xem sai lệch là **chủ ý thiết kế mới** (intentional change) hay là **lỗi lập trình** (stale/bug).
    *   **Lỗi / Sai lệch**: Tiến hành sửa đổi `Source Code` để tuân thủ quy chuẩn trong `rules.md`.
    *   **Quy tắc cũ / Thay đổi kiến trúc**: Cập nhật `rules.md` trước (chỉ khi bản thân quy chuẩn kỹ thuật của dự án thay đổi) để ghi nhận quy tắc mới $\rightarrow$ Đồng bộ `Source Code` (nếu cần).
    *   **Yêu cầu trực tiếp từ người dùng (User-directed change)**: Nếu người dùng hoặc maintainer yêu cầu thay đổi tính năng, kiến trúc hoặc quy tắc (chỉ áp dụng khi yêu cầu của người dùng có sửa code):
        1. Thực hiện thay đổi theo yêu cầu trên **Source Code**.
        2. Đánh giá xem thay đổi đó có làm thay đổi quy chuẩn của dự án (**`rules.md`**) hay không.
        3. Nếu có, cập nhật **`rules.md`**.
        4. Ghi `CHANGELOG.md`.
    *   **Trường hợp không rõ (UNKNOWN)**: Nếu AI không đủ bằng chứng để xác định liệu sai lệch là chủ ý hay lỗi, **bắt buộc phải đánh dấu UNKNOWN** và yêu cầu người dùng xác nhận thay vì tự suy đoán.
    *   **Không tự ý sửa**: Tuyệt đối không tự ý sửa `Source Code` chỉ để khớp với `rules.md` khi chưa xác minh `rules.md` vẫn là quy tắc hiện hành.

*   **Lưu ý**: Đa số các tính năng thông thường (ordinary features) không cần sửa `rules.md`.

*   **Ví dụ minh họa (Examples)**:
*   *Code khác rules.md vì rules.md cũ* $\rightarrow$ 1. Cập nhật rules.md; 2. Đồng bộ Source Code (nếu cần).
*   *Code khác rules.md do bug* $\rightarrow$ Sửa Source Code để tuân thủ rules.md.
*   *Người dùng yêu cầu thay đổi tính năng/kiến trúc* $\rightarrow$ 1. Sửa Source Code; 2. Đánh giá và cập nhật rules.md (nếu đổi quy chuẩn); 3. Ghi CHANGELOG.md.

---

## 2. Quy tắc Bảo trì tài liệu

*   Chỉ sửa tài liệu bị ảnh hưởng trực tiếp, giữ nguyên phần khác.
*   Quy tắc mới của một phân hệ ghi vào đúng file con trong `rules/` (thêm mục thì thêm vào bảng mục lục ở đầu file này); chỉ quy tắc áp cho **mọi** phân hệ mới ghi vào file này.
*   Đổi tên / dời / xoá file Swift: sửa đường dẫn tương ứng trong `rules.md` và `rules/*.md` nếu có nhắc tới. Index cấu trúc do `codegraph` tự lo (`codegraph sync`).

---

## 3. Khi nào phải soát lại tài liệu

Khi có một trong các thay đổi sau, kiểm tra quy tắc liên quan còn đúng không (sửa nếu quy chuẩn đổi) và ghi `CHANGELOG.md`: thêm / xoá / dời file Swift; đổi Public API của Manager, Service, ViewModel; đổi Protocol hay `@Model`; đổi phụ thuộc giữa các thành phần, máy trạng thái, quan hệ sở hữu, luồng điều hướng, Audio / TTS Pipeline.

---

## 4. Kiến thức Dự án & Cấu trúc Thư mục (Project Knowledge)

### 4.1. Cấu trúc thư mục mã nguồn
Dự án Tàng Công Các được tổ chức theo cấu trúc phân tầng nghiêm ngặt:
*   **Common (`Sources/Common`)**: Chứa các thành phần dùng chung cho toàn dự án.
    *   `Extensions/`: Các phần mở rộng (Extensions/Helpers) dùng chung (`String+HTML.swift`, `View+Keyboard.swift`, `String+Crypto.swift`...).
    *   `Services/`: Các Service/Manager dùng chung cho toàn bộ ứng dụng (`ImageCacheManager.swift`, `ToastManager.swift`...).
*   **Models (`Sources/Models`)**:
    *   `Database/`: All SwiftData persistable model classes (`Book`, `BookCollection`, `Chapter`, `DownloadTaskModel` — the `ModelContainer` schema in `FreeBookApp.swift` registers these four). `Extension` / `ExtensionRepositoryRecord` are **not** SwiftData since 1.3.529: they are `Codable` value types in `Models/Extensions/`, persisted as JSON by `ExtensionLibraryRepository`.
    *   `Dictionaries/`: All translation lookup data structure classes (`DoubleArrayTrie`, `TextDictionary`, `SearchEngine`).
*   **Views (`Sources/Views`)**: Tổ chức thành các thư mục con theo module chức năng độc lập:
    *   `Shelf/ShelfMain/`: Chỉ chứa kệ sách chính (`ShelfView.swift`).
    *   `Discovery/`: Tab Khám phá (`DiscoveryView.swift`).
    *   `BookDetail/`: Chi tiết sách (`BookDetailView.swift`).
    *   `Search/`: Tìm kiếm truyện (`SearchView.swift`).
    *   `Reader/`: Trình đọc truyện (`ReaderView.swift` và các view phụ trợ).
    *   `TTSWidget/`: Floating widget điều khiển giọng đọc trên trình đọc.
    *   `Dictionary/`: Tra cứu từ điển (`DictionaryHubView.swift`, `DictionaryListView.swift`...).
    *   `Download/`: Quản lý tiến trình tải sách (`DownloadTrackerView.swift`, `TaskOptionsSheet.swift`).
    *   `Extensions/`: Quản lý extension, chia làm các thư mục con `Config/`, `Store/`, `Manager/`.
    *   `Settings/`: Cấu hình hệ thống, chia làm các thư mục con `Main/`, `Search/`, `TTS/`.
    *   `Common/`: Các view phụ trợ dùng chung (`BypassWebView.swift`, `DocumentPicker.swift`, `BookCoverView.swift`...).
*   **Services (`Sources/Services`)**: Tổ chức thành các thư mục con theo mảng dịch vụ chức năng:
    *   `TTS/`: Dịch vụ phát âm TTS.
        *   Thư mục gốc `TTS/`: Các bộ điều khiển và định nghĩa dùng chung (`TTSManager.swift`, `EspeakPhonemizer.swift`, `WAVEncoder`...) và thư mục `Preprocessing/`.
        *   `NghiTTS/`: Chứa client NghiTTS và lõi Piper offline (`ONNXPiperEngine.swift`, `PiperTTSService.swift`, `ModelStore.swift`).
        *   `Siri/`: Chứa dịch vụ phát âm native Siri (`SiriTTSService.swift`).
        *   `Ext/`: Chứa dịch vụ phát âm qua Extension JS (`ExtTTSService.swift`).
    *   `Extensions/`: Engine chạy extension javascript.
        *   `Engine/`: Core thực thi JS (`JSExecutor.swift`, `JSDom.swift`, `JSCrypto.swift`).
        *   `Manager/`: `ExtensionManager.swift`.
    *   `Translation/`: Dịch thuật tự động.
        *   `Manager/`: `TranslationManager.swift`.
        *   `Utils/`: `TranslateUtils.swift`, `DictionaryCache.swift`.
    *   `Download/`: `DownloadManager.swift`, `BookDownloadWorker.swift`, `DownloadTaskOutcomeCalculator.swift`.
    *   `Logging/`: `AppLogger.swift`, `AppLogFiles.swift` (đường dẫn + xoay vòng file log, 1.3.518), `FileDescriptorCensus.swift` (đếm fd đang mở theo nhóm + nâng `RLIMIT_NOFILE` lúc khởi động — chẩn đoán cạn file descriptor, 1.3.517).
    *   `Diagnostics/`: `DeviceThermalMonitor.swift` (bộ ghi nhiệt: 1 mẫu/30 s — mức nhiệt, % CPU app, pin, sạc, Low Power, engine TTS — vào bộ đệm vòng 1.440 ô trong RAM, **không ghi đĩa**; bật ở `FreeBookApp.init`), `ThermalCSVExport.swift` (`Transferable`, CSV dựng trong RAM lúc chia sẻ) — 1.3.520.

### 4.2. JavaScript Core Runtime & JS Extensions Integration
→ `rules/extensions.md`.

---

## 5. Các Quy định Lập trình chi tiết (Coding Rules)

### 5.1. SwiftData Rules
*   **Tên**: Không sử dụng bộ lọc chuỗi trên Predicate trong `@Query`
*   **Loại quy tắc**: **Observed Rule**
*   **Mô tả**: Tránh viết các câu lệnh truy vấn lọc chuỗi trực tiếp trong Predicate của SwiftUI `@Query`. Thay vào đó, hãy query toàn bộ danh sách và thực hiện lọc trên RAM bằng computed property.
*   **Lý do**: Bộ dịch truy vấn SQLite của SwiftData trên iOS 17 gặp lỗi dịch câu lệnh chuỗi gây ra kết quả không chính xác hoặc lỗi biên dịch.
*   **Ví dụ đúng**:
    ```swift
    @Query private var allExtensions: [Extension]
    private var activeExtensions: [Extension] {
        allExtensions.filter { !$0.localPath.isEmpty && $0.isEnabled }
    }
    ```
*   **Ví dụ sai**:
    ```swift
    @Query(filter: #Predicate<Extension> { !$0.localPath.isEmpty && $0.isEnabled })
    private var activeExtensions: [Extension]
    ```

### 5.2. Architecture Rules
*   **Tên**: Không import SwiftUI vào các lớp nghiệp vụ Manager / Service
*   **Loại quy tắc**: **Observed Rule**
*   **Mô tả**: Tầng Manager và Service tuyệt đối không được import framework `SwiftUI` hay giữ tham chiếu đến giao diện (View).
*   **Lý do**: Đảm bảo tính độc lập của logic nghiệp vụ, phục vụ unit testing dễ dàng và ngăn chặn rò rỉ bộ nhớ.
*   **Ví dụ đúng**:
    ```swift
    // Trong Sources/Services/Translation/Manager/TranslationManager.swift
    import Foundation
    public final class TranslationManager: ObservableObject { ... }
    ```
*   **Ví dụ sai**:
    ```swift
    import SwiftUI
    public final class TranslationManager: ObservableObject {
        var statusLabelView: Text? // Vi phạm kiến trúc
    }
    ```

### 5.3. Concurrency Rules
*   **Tên**: Sử dụng ModelContext riêng biệt cho tác vụ chạy nền (Background Tasks)
*   **Loại quy tắc**: **Observed Rule**
*   **Mô tả**: Mọi thao tác ghi hoặc cập nhật thực thể SwiftData trong các tác vụ nền phải tạo một `ModelContext` mới từ `ModelContainer` dùng chung và không dùng chung context với MainActor.
*   **Lý do**: Tránh lỗi tranh chấp dữ liệu và lỗi crash truy cập sai luồng của SwiftData.
*   **Ví dụ đúng**:
    ```swift
    private func executeTask(_ task: DownloadTask, container: ModelContainer) async {
        let bgContext = ModelContext(container)
        let allBooks = (try? bgContext.fetch(FetchDescriptor<Book>())) ?? []
        try? bgContext.save()
    }
    ```
*   **Ví dụ sai**:
    ```swift
    private func executeTask(_ task: DownloadTask, container: ModelContainer) async {
        let allBooks = (try? viewModel.modelContext.fetch(FetchDescriptor<Book>())) ?? []
        try? viewModel.modelContext.save()
    }
    ```

### 5.4. SwiftUI Rules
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
*   **Tên**: Chuẩn hoá kích thước Header, Toolbar Icon và khoảng cách nút bấm
*   **Loại quy tắc**: **Normative Rule**
*   **Mô tả**:
    *   **Kích thước Icon Header chuẩn**: Mọi icon trên Header, NavigationBar, Toolbar của toàn bộ các màn hình bắt buộc dùng font `.system(size: 17, weight: .semibold)` (tương đương chuẩn Apple SF Pro Header Action). Nghiêm cấm dùng icon tùy tiện (`.title3` 20pt, 13pt, 14pt hoặc default regular).
    *   **Khung chạm (Hitbox) & Khoảng cách (Spacing)**:
        *   Custom Header Bar / Toolbar: Khoảng cách giữa các nút liền kề tối thiểu **`6pt`**; khung chạm (hitbox) tối thiểu **`36 x 36pt`** (khuyến nghị **`36 x 38pt`**).
        *   **Cụm nút đứng liền nhau** (1.3.665, người dùng duyệt): gộp vào **một** `ToolbarItem`/`HStack` cách nhau **`2pt`**, khung icon rộng **`32pt`** (`HeaderButtonMetrics`), icon vẫn 17pt; nút tròn có nền giữ 38, cách **`4pt`**. Ngoại lệ giữ chuẩn `6pt`/36 ở dòng trên: header Reader và cụm nút phải của trình phát video.
        *   Nút tròn (Circle button): Kích thước chuẩn **`38 x 38pt`** (icon 17pt semibold).
        *   Nút dạng viên thuốc (Pill/Capsule button) cùng hàng: Chiều cao chuẩn **`38pt`** (`frame(height: 38)`, `cornerRadius: 19`).
        *   Nút Quay lại (Back button): Khung bấm mở rộng tối thiểu **`38 x 44pt`** để chạm dễ dàng.
        *   Menu phụ / mục lục chương lồng bên trong: Kích thước icon chuẩn **`14pt semibold`**, frame tối thiểu **`32 x 32pt`**, spacing tối thiểu **`4pt`**.
*   **Lý do**: Đảm bảo trải nghiệm thị giác đồng nhất, cân đối thẩm mỹ trên toàn app và ngăn chặn tình trạng nút bấm quá sát nhau hoặc icon lệch kích thước khi bổ sung màn hình mới.
*   **Ví dụ đúng**:
    ```swift
    // Navigation Toolbar icon chuẩn
    ToolbarItem(placement: .primaryAction) {
        Button(action: showOptions) {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 17, weight: .semibold))
        }
    }

    // Custom Header HStack
    HStack(spacing: 6) {
        Button(action: openSearch) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 36, height: 38)
        }
    }
    ```
*   **Ví dụ sai**:
    ```swift
    // Icon quá nhỏ, quá lớn hoặc thiếu semibold
    Image(systemName: "ellipsis.circle")
    Image(systemName: "gearshape")
        .font(.title3) // 20pt, quá to
    HStack(spacing: 2) { ... } // Dính sát, khó bấm
    ```

*   **Tên**: Không tô nền đặc bằng màu nhấn
*   **Loại quy tắc**: **Normative Rule** (cưỡng chế bởi `check_architecture.py` — luật `WHITE_TINT_FILL`)
*   **Mô tả**: Trước 1.3.678 `MainTabView` đặt `.tint(.white)` toàn cục, nên `Color.accentColor` và `.borderedProminent` không kèm `.tint(…)` là **nền trắng**; chữ trắng lên đó vô hình (lỗi đã gặp ở 1.3.447 màn thư viện giọng VieNeu và 1.3.572 các màn nguồn Legado). Từ 1.3.678 màu nhấn do người dùng chọn (`AppAccentColor`, áp bằng `.appAccentTint()`, mặc định Xanh ngọc); luật giữ nguyên vì nền nhấn đổi theo lựa chọn nên màu chữ trên nền nhấn phải do một chỗ quyết định (`AppFilledButtonStyle`, mặc định màu nhấn). Nút nền đặc dùng `.buttonStyle(.appFilled)` hoặc `.appFilled(<màu>)` (`AppFilledButtonStyle`); `.borderedProminent` chỉ khi kèm `.tint(<màu khác trắng>)`; chip đang chọn theo kiểu `ExtensionKindFilterBar` (chữ `.accentColor`, nền `Color.accentColor.opacity(0.18)`, viền `opacity(0.6)`). Hình vẽ (`.fill(Color.accentColor)`, vd thanh tua) không bị cấm.
*   **Ví dụ đúng**:
    ```swift
    Button("Đăng nhập", action: submit).buttonStyle(.appFilled)
    Button("Duyệt", action: approve).buttonStyle(.borderedProminent).tint(.purple)
    ```
*   **Ví dụ sai**:
    ```swift
    Text("Đăng nhập").foregroundColor(.white).background(Color.accentColor, in: Capsule())
    Button("Duyệt", action: approve).buttonStyle(.borderedProminent)
    ```

### 5.5. Audio Rules
*   **Tên**: Tránh chặn Main Thread bằng Semaphore khi tải WebView ngầm
*   **Loại quy tắc**: **Recommended Rule**
*   **Mô tả**: Không sử dụng `DispatchSemaphore` chờ đồng bộ trên Main Thread khi chạy `WKWebView` để bypass Cloudflare hoặc nạp web động.
*   **Lý do**: Gây hiện tượng Deadlock vĩnh viễn vì WKWebView yêu cầu chạy trên Main Thread nhưng Main Thread lại bị Semaphore khóa cứng.
*   **Ví dụ đúng**:
    ```swift
    func loadWebView(url: URL) async -> String {
        return await withCheckedContinuation { continuation in
            loader.load(url: url) { html in
                continuation.resume(returning: html)
            }
        }
    }
    ```
*   **Ví dụ sai**:
    ```swift
    let semaphore = DispatchSemaphore(value: 0)
    DispatchQueue.main.async {
        loader.load(url: url) { html in
            semaphore.signal()
        }
    }
    _ = semaphore.wait(timeout: .now() + 5.0) // Gây Deadlock vĩnh viễn trên Main Thread
    ```

### 5.6. TTS Rules
*   **Tên**: Dọn dẹp cửa sổ trượt prefetch audio của đoạn văn
*   **Loại quy tắc**: **Observed Rule**
*   **Mô tả**: Bộ đệm audio đoạn văn là `preloadedData` (dữ liệu WAV/MP3) đi kèm `preloadedDurations`; mọi index nằm ngoài cửa sổ trượt hiện hành phải bị loại bỏ. Cửa sổ khác nhau theo engine:
    *   Google/Ext (`updatePrefetchWindow`): giữ `[N, N + count]` với `count = max(1, min(10, currentPrefetchCount))` — `currentPrefetchCount` lấy từ `googlePrefetchCount` (2-10) hoặc `preload_size` của extension.
    *   NghiTTS (`updateNghiPrefetchWindow`): giữ đoạn hiện tại `N`, đoạn kế `N + 1` (slot bắt buộc), tối đa `NghiSynthesisPolicy.maxOptionalReserveItems` (2) optional reserve từ `N + 2`, cộng audio chương kế do `TTSChapterPrefetcher` giữ riêng.
*   **Lý do**: Buffer âm thanh thô tiêu tốn rất nhiều bộ nhớ RAM, nếu không dọn dẹp sẽ gây crash app vì cạn bộ nhớ (OOM).
*   **Ví dụ đúng**:
    ```swift
    let cacheKeepIndices = Set(Array(N...(N + count)))
    for idx in preloadedData.keys where !cacheKeepIndices.contains(idx) {
        preloadedData.removeValue(forKey: idx)
        preloadedDurations.removeValue(forKey: idx)
    }
    ```
*   **Ví dụ sai**:
    ```swift
    preloadedData[index] = data // Không bao giờ giải phóng
    ```

### 5.7. Extension Rules
*   **Tên**: Phân tách vòng đời JSExecutor bóc tách, Ext TTS và Tải truyện (Download)
*   **Loại quy tắc**: **Normative Rule**
*   **Mô tả**:
    * Các tác vụ bóc tách nội dung ngắn hạn (`search`, `detail`, `toc`, `home`, `genre`) tiếp tục tạo `JSExecutor` ngắn hạn và giải phóng sau mỗi lần chạy.
    * Ext TTS được phép dùng một `ExtTTSRuntime` actor giữ `JSExecutor` lâu dài cho extension/config đang hoạt động vì TTS gọi cùng script theo từng chunk.
    * Tác vụ tải/xuất truyện của `DownloadManager` sử dụng duy nhất một `BookDownloadWorker` actor cho mỗi sách để giữ `JSExecutor` chạy tuần tự cho toàn bộ các chương của tác vụ đó, hỗ trợ ngắt hủy request tức thì và giải phóng khi hoàn tất.
*   **Lý do**: Bóc tách đơn lẻ cần cô lập trạng thái; Ext TTS và Download cần tránh tạo và bootstrap lại `JSContext` hàng trăm lần liên tục cho cùng một sách.
*   **Ví dụ đúng**:
    ```swift
    public func chap(url: String) async throws -> String {
        let executor = JSExecutor(localPath: localPath, downloadUrl: downloadUrl)
        return try await executor.runAsync(...)
    }

    actor ExtTTSRuntime {
        private var executor: JSExecutor? // Dùng tuần tự cho TTS hiện tại
    }

    actor BookDownloadWorker {
        private var executor: JSExecutor? // Dùng tuần tự cho tác vụ tải/xuất sách hiện tại
    }
    ```
*   **Ví dụ sai**:
    ```swift
    public final class ExtensionManager {
        private let sharedExecutor = JSExecutor() // Dùng chung không kiểm soát cho mọi loại script
    }
    ```

### 5.7.1. Remote TTS Scheduling Rules
→ `rules/tts-playback.md`.

### 5.7.2. NghiTTS Energy Rules
→ `rules/tts-playback.md`.

### 5.8. Memory Rules
*   **Tên**: Tránh giữ strong reference `self` trong callback âm thanh ngầm
*   **Loại quy tắc**: **Observed Rule**
*   **Mô tả**: Dùng `[weak self]` ở các callback schedule buffer hoặc các block xử lý luồng âm thanh ngầm.
*   **Lý do**: Tránh tạo ra strong reference cycle giữ chặt `TTSManager` hoặc View Model trong bộ nhớ RAM, gây rò rỉ bộ nhớ.
*   **Ví dụ đúng**:
    ```swift
    player.scheduleBuffer(buffer, at: nil, options: []) { [weak self] in
        DispatchQueue.main.async {
            guard let self = self, self.isPlaying else { return }
            self.nextParagraph()
        }
    }
    ```
*   **Ví dụ sai**:
    ```swift
    player.scheduleBuffer(buffer, at: nil, options: []) {
        self.nextParagraph()
    }
    ```

### 5.9. Logging Rules
*   **Tên**: Ghi log ngoại lệ chi tiết của JS Engine ra tệp logs
*   **Loại quy tắc**: **Observed Rule**
*   **Mô tả**: Toàn bộ thông tin crash, exception của JS phải được lưu vào file `app_logs.txt` trong thư mục `applicationSupportDirectory` (không phải `Documents`). `AppLogger.init` set `isLoggingEnabled = false` mỗi lần khởi chạy, nên phải bật lại trong Settings mới thấy log mới. Từ 1.3.518 việc ghi chạy trên một serial queue nền của `AppLogger` (luồng gọi không chờ đĩa; crash có thể mất vài dòng cuối) và file được xoay vòng theo `AppLogFiles`: `app_logs.txt` quá 2 MB thì đẩy thành `app_logs.1.txt` … `app_logs.4.txt` (cũ nhất bị xoá, tổng ≤ ~10 MB). Màn "Ghi log hệ thống" (Cài đặt → Nhà Phát Triển, `LogSettingsView`, 1.3.520) xuất **tất cả** file và "Xóa" xoá **tất cả** file; "Sao chép" chỉ lấy file mới nhất; màn này còn hiện số fd đang mở và danh sách file. Handle của file đang ghi được mở một lần rồi giữ suốt phiên; `clear`/`logFileSize`/`readLogContents` không đóng nó (đọc qua chính handle `forUpdating`) để vẫn ghi/đọc được khi tiến trình đã cạn fd. Việc xoay vòng chỉ đổi tên/xoá file (không cần fd); không mở nổi file mới thì ghi tiếp vào handle cũ. Ngoại lệ (1.3.517, yêu cầu người dùng 2026-10-12): (1) **dòng lỗi** — chuỗi chứa `❌` — luôn được `AppLogger.log` ghi dù công tắc tắt, nên log lỗi mới phải đánh dấu `❌` (và không gắn `❌` cho dòng thường để lách công tắc); (2) `AppLogger.logAlways` ghi bất kể công tắc, **chỉ** dành cho chẩn đoán fd: `FileDescriptorCensus` (từ 1.3.520 census còn ghi dòng `[FD] detail` cho nhóm fd vừa tăng và `live=[…]` số `JSExecutor`/`WebViewLoader`/`VisibleWebView` đang sống; handle log đặt `FD_CLOEXEC`), `FileDescriptorStepProbe` (1.3.521: `[FD] step=…`/`[FD] tick …` đo fd trước/sau từng bước của đoạn audio khi app ở nền) và `FileDescriptorSweeper` (1.3.521: `[FD] sweep …` khi tự đóng fd mồ côi — chỉ fd chỉ-đọc, không CLOEXEC, vị trí 0, không phải SQLite, thành đống ≥ 4 và đã thấy ≥ 45 giây; công tắc "Tự dọn file mở thừa" trong màn Ghi log hệ thống) (~1 dòng/chương, handle mở từ lúc khởi động để vẫn ghi được khi tiến trình đã cạn fd); code khác không được dùng nó.
*   **Lý do**: Nhà phát triển ứng dụng cài app qua LiveContainer test trực tiếp trên iOS vật lý, không thể debug qua Xcode Console.
*   **Ví dụ đúng**:
    ```swift
    context.exceptionHandler = { context, exception in
        let desc = exception?.toString() ?? ""
        AppLogger.shared.log("❌ JSContext Exception: \(desc)")
    }
    ```
*   **Ví dụ sai**:
    ```swift
    context.exceptionHandler = { context, exception in
        print("❌ JSContext Exception: \(exception)")
    }
    ```

### 5.10. Performance Rules
*   **Tên**: Giới hạn lưu tiến độ đọc (Debounce DB Save)
*   **Loại quy tắc**: **Observed Rule**
*   **Mô tả**: Chỉ thực hiện lưu DB tiến độ khi người dùng dịch chuyển ít nhất 3 đoạn văn trở lên và áp dụng trì hoãn lưu 3 giây (`Task.sleep`).
*   **Lý do**: Giảm tần suất ghi đĩa I/O của SwiftData liên tục khi người đọc cuộn trang nhanh, tránh làm đơ/lag UI.
*   **Ví dụ đúng**:
    ```swift
    if abs(newProgress.paragraphIndex - last.paragraphIndex) >= 3 {
        dbSaveTask?.cancel()
        dbSaveTask = Task {
            try? await Task.sleep(nanoseconds: 3 * 1_000_000_000)
            repository.saveProgress(newProgress)
        }
    }
    ```
*   **Ví dụ sai**:
    ```swift
    repository.saveProgress(newProgress)
    ```

### 5.11. Testing Rules
Tầng test không tồn tại (xem `AGENTS.md`, mục "Tests"). Phần kiểm link tài liệu cũ → `rules/retired.md`.

### 5.12. Coding Rules
*   **Tên**: Save path plugin gốc vào `downloadUrl` khi đồng bộ repo
*   **Loại quy tắc**: **Observed Rule**
*   **Mô tả**: Lưu trực tiếp thuộc tính `path` từ `plugin.json` của repo vào `downloadUrl` của model `Extension`.
*   **Lý do**: Đảm bảo link tải zip của plugin chính xác và thống nhất.
*   **Ví dụ đúng**:
    ```swift
    extension.downloadUrl = item.path
    ```
*   **Ví dụ sai**:
    ```swift
    extension.downloadUrl = "https://raw.githubusercontent.com/.../plugin.zip"
    ```

---

## 6. Quy định mở rộng về Chất lượng Code (AI Expanded Policies)

### 6.1. Quy tắc Biên dịch & An toàn Concurrency (Compile & Concurrency Rules)
- **Compile Rule**: Mọi thay đổi mã nguồn phải cố gắng giữ khả năng biên dịch thành công của dự án. Tránh tuyệt đối các lỗi về thiếu ký hiệu (missing symbols), vi phạm Actor isolation (`@MainActor`), xử lý sai luồng SwiftData (phải dùng background context riêng) và vòng lặp tham chiếu mạnh (retain cycles/strong reference).
- **UNKNOWN Rule**: Khi xây dựng các đồ thị phân tích (Call Graph, State Machine, Ownership Graph, Dependency, Event Graph), nếu phương pháp phân tích tĩnh (static analysis) không thể chứng minh hoặc xác thực một mối quan hệ/đường gọi cụ thể (ví dụ: callback, dynamic dispatch, dynamic event), bắt buộc phải đánh dấu mối quan hệ đó là `UNKNOWN` hoặc `PARTIAL` kèm theo lý do cụ thể, tuyệt đối không được tự ý suy đoán dựa trên kinh nghiệm.

### 6.2. Validation
Chạy `python Scripts/check_architecture.py` trước và sau khi sửa. Quy trình `validate_links.py` / manifest đã nghỉ hưu → `rules/retired.md`.

### 6.3. Thiết kế Kiến trúc & Tối ưu hóa Hiệu năng (Performance & Memory Rules)
- **Architecture Decision Rule**: Ưu tiên tối đa việc tái sử dụng các lớp Manager, Service và ViewModel sẵn có trong dự án (ví dụ: `TTSManager`, `ExtensionManager`, `DownloadManager`, `TranslationManager`). Tránh tạo ra duplicate logic hoặc tự ý xây dựng lại các kiến trúc thiết kế mới song song nếu không có yêu cầu cụ thể từ người dùng.
- **Logging Rule**: Mọi log runtime trong mã nguồn Swift hoặc engine JS phải sử dụng tiện ích `AppLogger` để ghi trực tiếp vào tệp logs `app_logs.txt` trong thư mục `applicationSupportDirectory` của thiết bị. Không sử dụng hoặc phụ thuộc vào Xcode Console (do môi trường chạy thực tế là LiveContainer trên iOS vật lý không thể đính Xcode). `AppLogger.log` tự gọi `print` bên trong — luật "không `print`" là không gọi trực tiếp ở nơi khác.
- **Performance & Memory Rules**:
  * Tránh khởi tạo lại thực thể `AVAudioEngine` nhiều lần không cần thiết.
  * NGHI-TTS playback must run strictly via `AVAudioPlayer` double-buffering queue (`NghiAudioPlayerQueue`). `AVAudioEngine` node streaming path must not be used.
  * Technical split chunks (`TTSBoundaryKind.technicalChunk`) must not append `paragraphPauseDuration` (0.5s) silence; paragraph silence applies only to `.paragraphEnd` or `.chapterEnd`.
  * Scheduled handoff transitions must call `commitParagraphState` without re-invoking `speakCurrent()` to prevent double-play bugs.
  * Tránh truy vấn (fetch) SwiftData dư thừa; ưu tiên sử dụng RAM cache (`ChapterCache`, `bookDicts`).
  * Đảm bảo hủy các `Task` chạy ngầm ngắt quãng (`Task.sleep`, prefetch tasks), gỡ bỏ `NotificationCenter` observers khi View hoặc ViewModel deinit để triệt tiêu nguy cơ rò rỉ bộ nhớ (retain cycle).

---

## 7. Checklist Tự kiểm tra trước khi Hoàn thành (AI Review Checklist)

Trước khi kết thúc lượt và thông báo hoàn thành, AI bắt buộc phải tự đánh giá mã nguồn và tài liệu theo checklist sau:
- [ ] **Compile**: Mã nguồn sửa đổi biên dịch thành công, không vi phạm Actor isolation, không lỗi threading SwiftData?
- [ ] **Architecture**: Tái sử dụng components cũ tối đa, tránh tạo logic trùng lặp, giữ vững Clean Architecture?
- [ ] **Extension**: Giữ nguyên tính tương thích ngược, không đổi API của tiện ích mở rộng nếu không được yêu cầu?
- [ ] **TTS & Audio**: Dọn dẹp `preloadedData`/`preloadedDurations` đúng cửa sổ trượt của từng engine (Google/Ext `[N, N + count]`, NghiTTS `N` + `N+1` + tối đa 2 optional reserve), tránh retain cycle?
- [ ] **UI & Header Standard**: Toàn bộ icon Header/Toolbar tuân thủ chuẩn font `.system(size: 17, weight: .semibold)`, hitbox tối thiểu 36x36pt (khuyến nghị 36x38pt), spacing tối thiểu 6pt; cụm nút liền nhau theo `HeaderButtonMetrics` (cách 2pt, khung 32pt)?
- [ ] **Validation**: `check_architecture.py` không thêm violation mới; đã ghi `CHANGELOG.md`; đã đọc file con `rules/*.md` khớp phần vừa sửa?

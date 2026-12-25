# Quy chuẩn: Tiện ích JavaScript

> Tách nguyên văn từ `rules.md` (1.3.1416), thẩm quyền ngang `rules.md`. File dài: `grep -n "^## "` rồi chỉ đọc mục khớp việc đang làm.

## Extension origin and editor-run invariants (1.3.351)

* **`Extension.installOrigin` is the durable source of install provenance.** Views may display it but must not assign it directly; writes go through `UpsertExtensionCommand.installOrigin` or `ExtensionTransactionCoordinator.setInstallOrigin`. Repository installs must set `repository` and import zip must set `importZip`. `debugServer` only survives on rows installed before the LAN debug server was removed (1.3.1263); nothing writes it anymore.
* **The debug badge is presentation-only.** It is derived from `Extension.showsDebugBadge`; do not add a second persisted badge flag or a separate cache. The fallback heuristic exists only for rows created before `installOrigin` shipped.
* **~~Script Editor Run must reuse the debug pipeline~~ — no longer applies.** The editor's Run and `ExtensionDebugConsoleView` were removed in 1.3.443; `ExtensionDebugScriptScanner` and `ExtensionDebugRunner` went with the LAN debug server in 1.3.1263. The editor has no JS execution path; adding one is a new decision, not a restore.
* **A widget jump to the current TTS highlight is an explicit re-enable signal for Reader auto-scroll.** `ReaderView` may set `isAutoScrollDisabled = false` when handling `navigateReaderToPlayingChapter`; TTS widget and Shelf must not learn about that state.

## Extension store invariants (1.3.529)

Tiện ích và kho **không** còn nằm trong SwiftData. Nguồn sự thật là file JSON dưới `applicationSupport/extension_store/` (`installed.json`, `repositories.json`, `registry/<sha256(url)>.json`, `local_storage.json`). Gói tiện ích nằm ở `extensions/` theo `Extension.folder`: mỗi tiện ích JS **một file** `extensions/js/<packageId>.json`, mỗi nguồn Legado **một file** `extensions/legado/<packageId>.json` (1.3.756).

* **Gói một file (1.3.756).** `js/<id>.json` = `ExtensionPackageBundle` (`bundleFormat`, `files` = `plugin.json` nguyên văn + mọi `*.js` theo đường dẫn tương đối, `icon` = base64 `icon.png`); `legado/<id>.json` = nguyên văn `source.json`, **không** có `plugin.json` (`version` ở bản ghi, `type`/manifest dựng trong RAM qua `LegadoSourceManifest`, cờ NSFW do `LegadoSourceStore.makeCommand` mang trong `UpsertExtensionCommand.declaredNsfw` — coordinator không đọc manifest Legado). **Đọc** nội dung gói chỉ qua `ExtensionPackageReader` (hiểu cả thư mục cũ: bản ghi chuyển lỗi, thư mục nháp debug); **ghi** gói JS chỉ qua `ExtensionPackageWriter` (một hàng đợi tuần tự, gom bằng `TextEncodingDecoder`, ghi nguyên tử); nguồn Legado qua `LegadoSourceStore` (`fileQueue`, ghi nguyên tử). Không ghép `plugin.json` / `src/` / `icon.png` vào `localPath` ở nơi khác. Dữ liệu cũ chuyển một lần mỗi bản ghi lúc mở app (`ExtensionPackageLayoutMigrator`, không cờ hoàn tất — xét `folder` từng bản ghi) rồi dọn thư mục cũ trên nền **chỉ khi** đọc được `installed.json`. `extensions/common/` đã bỏ.

* **Đọc qua `ExtensionLibraryRepository`, ghi qua `ExtensionTransactionCoordinator` — không có đường thứ ba.** View đọc `.installed` (tiện ích chạy được) hoặc `.catalog` (đã cài ∪ mục registry chưa cài, `folder == ""`) trong `body`; Observation tự vẽ lại. Tầng nền (actor, `Task.detached`, thread JS) chỉ dùng các hàm `nonisolated static` gọi qua **tên type** (`ExtensionLibraryRepository.snapshot(packageId:)`, `installedSnapshot()`, `catalogSnapshot(packageId:)`, `repositoriesSnapshot()`, `packageId(forLocalPath:)`) — không chạm `.shared` ngoài MainActor. Không ai khác đọc/ghi file trong `extension_store/` ngoài `Sources/Services/Extensions/Store/*`.
* **`Extension` là struct.** Biến/`@State` giữ `Extension` là bản chụp: sau khi ghi (config, metadata, ghim) phải tra lại theo `packageId`. So sánh bằng `==`, không `===`. Không cache `Extension` lâu dài (lý do `ReaderViewModel` bỏ `cachedExt`).
* **Đường dẫn lưu tương đối.** Index chỉ lưu `folder` (phần sau `extensions/`); `localPath` là computed từ `ExtensionFolderLocator.extensionsRoot`. Không lưu đường dẫn tuyệt đối vào index/UserDefaults. TTS tiện ích cũng vậy (1.3.530): `TTSManager.extensionLocalPath` tính lại từ `tool` (= `packageId`) qua `ExtensionLibraryRepository` lúc `init` và `initialize(container:)` (`TTSManager+ExtensionPath`), không còn ghi `ttsExtensionLocalPath`.
* **`remoteVersion`/`hasUpdate` không lưu** — repository ghép tiện ích với dòng registry của **đúng** kho `repositoryUrl` theo tên + tác giả → `packageId` (mã trơn hoặc `<mã>__<tác giả>`; **không** ghép chỉ theo tên — kho nhiều tác giả cùng tên sẽ trả nhầm bản) (`ExtensionCatalogIdentity.RegistryIndex`, 1.3.753) (không fallback kho khác — tiện ích zip/debug có `repositoryUrl == nil` thì không bao giờ "có cập nhật"). Upsert chỉ áp cho tiện ích **đã cài** và chỉ nhận `repositoryUrl` khi kho đó đã tồn tại ⇒ restore phải thêm kho trước.
* **Gỡ = xoá sạch** bản ghi + namespace `localStorage` (`uninstallExtension`/`deleteExtension`); **cập nhật** giữ `configJson`, `pinnedAt`, `lastUsedAt`, `localStorage`. Audit (gói không còn trên đĩa theo `ExtensionPackageReader.isPresent`: file gói tồn tại, hoặc thư mục cũ có `plugin.json`) gỡ bản ghi nhưng giữ `localStorage`.
* **`localStorage` của JS khoá theo namespace, không theo đường dẫn.** `packageId` cho tiện ích đã cài, `"global"` khi executor không có `localPath`, `"path:" + md5(path)` cho thư mục ngoài `extensions/` (draft debug). Khoá `UserDefaults` cũ `vbook_ext_storage_*` chỉ còn được migrator đọc và bị `BackupSettingsArchiver` chặn cả hai chiều. `ExtensionLocalStorageStore` được gọi từ thread JavaScriptCore: API đồng bộ, lock ngắn, ghi file gom ~2 s, flush khi app vào nền.
* **Thứ tự hiển thị nằm ở `ExtensionSortPolicy`:** ghim (`pinnedAt` tăng) → vừa dùng (`lastUsedAt` giảm) → A-Z. Chỉ áp ở chọn nguồn Khám phá và tab "Tất cả tiện ích" (sau 2 khoá có cập nhật → đã cài); Tìm kiếm và TTS giữ thứ tự riêng. `markUsed` chỉ gọi ở thao tác duyệt chủ động (chọn nguồn, tìm kiếm **một** nguồn, mở chi tiết truyện) — không ở tải chương nền/đọc chương/TTS. `lastUsedAt` và `localStorage` của tiện ích bị loại khỏi fingerprint backup để duyệt nguồn / token JS tự làm mới không kích auto-backup (vẫn được sao lưu ở lượt kế tiếp).
* **Migrate SwiftData → JSON chạy một lần, trước `ModelContainer`** (`LegacyExtensionSQLiteMigrator`, gọi trong `FreeBookApp.init`). Nó đọc sqlite thô từ bản `VACUUM INTO` `extension_store/legacy/library-pre-ext.sqlite` (chép cả DB, kể cả sách — lưới an toàn), cờ `migratedFromLegacy` trong `installed.json` ghi **cuối cùng**. Đừng xoá bản chép này cho tới khi đã quyết (plan 2026-10-16 §9).

## Danh tính `packageId` của đường cài tiện ích (1.3.325, rút gọn 1.3.1264)

Debug Server (LAN) cùng đường cài nháp `draft.install` / `draft.rollback`, kho nháp `extension-drafts/`, `ExtensionDraftInstaller`, `ExtensionDebugInstallGate` và mục "Quy chuẩn cho debug server (1.3.303)" đã **gỡ ở 1.3.1263** (anh Bửu: "dọn luôn debug server LAN đi") — các luật riêng của chúng hết hiệu lực. Luật còn lại áp cho hai đường cài:

* **`packageId` là danh tính do *app* suy từ `plugin.json`.** Hai đường cài (repo sync, import zip) phải cho **cùng một** id với cùng một cái tên — sửa luật ở một chỗ thì phải sửa cả `ExtensionSyncCommandBuilder.packageId(forName:)` và `ExtensionManager.installFromLocalZip`, nếu không thư viện sẽ có hai hàng cho một extension. **Ngoại lệ có chủ ý (1.3.753):** danh mục kho coi **tên + tác giả** là danh tính — mục cùng tên khác tác giả với một tiện ích đã giữ mã (bản đã cài, hoặc mục của kho đứng trước) là tiện ích khác, nhận mã `<mã>__<tác giả>` (`ExtensionCatalogIdentity`) và cài song song được. Tiện ích đã cài không bao giờ đổi mã. Import zip vẫn chỉ theo tên ⇒ import zip một tiện ích trùng tên với bản đã cài vẫn đè bản cùng mã như trước.
* **Ghi index tiện ích chỉ qua `ExtensionTransactionCoordinator` (`@MainActor`)**, file trước, bản ghi sau — bản ghi trỏ vào thư mục không tồn tại là lỗi im lặng ở mọi màn đang đọc `ExtensionLibraryRepository`.

## Quy chuẩn cho trace debug extension (1.3.302)

Ba luật này là **bắt buộc** với mọi thay đổi chạm lớp phát trace của `JSExecutor` (`ExtensionDebugEventSink` / `Event` / `EventHub` / `Session` / `SourceLocation` / `Redactor`). Từ 1.3.1263 không còn ai tạo sink (bộ chạy `ExtensionDebugRunner` gỡ cùng Debug Server) ⇒ `debugSink` luôn `nil` ở production; lớp này giữ vì gỡ phải sửa lõi chạy JS. Luật 4 cũ (`ExtensionDebugEntrypoint.jsArguments`) hết hiệu lực cùng file đó.

1. **`ExtensionDebugEventSink.emit` không được blocking.** Nó bị gọi từ thread đang chạy JavaScript (trong `@convention(block)` của JavaScriptCore) và từ callback `URLSession`. Cấm `await`, cấm I/O, cấm giữ khoá qua một lời gọi khác. Đó là lý do sink là `final class` + `NSLock` chứ không phải `actor` — mọi việc nặng thuộc `ExtensionDebugEventHub`.
2. **Redact ở phía tạo event, không ở phía gửi.** `ExtensionDebugEvent` được coi là đã sạch từ lúc khởi tạo. Không thêm hàm nào vào `ExtensionDebugRedactor` để nhận header, cookie, request/response body, nội dung chương, `configJson` hay localStorage — việc **không có hàm** là chốt an toàn, không phải thiếu sót.
3. **Trace không được phụ thuộc `AppLogger`.** Không đọc `isLoggingEnabled`, không tail `app_logs.txt`. `AppLogger.init` tự tắt log mỗi lần khởi chạy nên log file không dùng được làm giao thức debug; đó là lý do phân hệ này tồn tại.

Thêm `case` vào `ExtensionDebugEvent.Category` là đổi contract ⇒ nâng `ExtensionDebugEvent.contractVersion`, không thêm im lặng.

## 4.2. JavaScript Core Runtime & JS Extensions Integration
*   **Script Entrypoint**: Tên hàm bắt đầu thực thi bên trong toàn bộ các tệp JavaScript (`search.js`, `detail.js`, `toc.js`, `chap.js`, `genre.js`, `home.js`) phải là `execute(...)`, được gọi bất đồng bộ qua `runAsync` trong `ExtensionManager.swift`.
*   **Script File Path Resolution**: Các tệp JS script có thể đặt ở thư mục gốc của extension hoặc trong thư mục `src/`. `ExtensionManager` sẽ quét cả hai vị trí này.
*   **Injected Global JS Objects**: Các đối tượng global được inject vào `JSContext`:
    *   `Html`: Parser cầu nối DOM (`Html.parse(...)`, `element.attributes()`, `elements.isEmpty()`, `elements.map()`).
    *   `console`, `Console`, `print`, `Log`: Chuyển hướng `log` ra console in logs (`AppLogger`).
    *   `fetch`: API tải mạng đồng bộ/bất đồng bộ kèm `response.statusText`, `url`, `headers`, `header()`, `blob()`, `request`.
    *   `Response`: `Response.success(data)` và `Response.error(message)`.
    *   `Engine`: Headless browser giả lập (`Engine.newBrowser()`, `newVisibleBrowser()`).
    *   `Qt`: Quick Translator bridge (`Qt.translate(text, to, extras)`) và các tiện ích mã hóa.
    *   `localStorage`, `cacheStorage`, `localConfig`, `localCookie`: Hệ thống lưu trữ và cấu hình tiện ích mở rộng.
    *   `UserAgent`, `Crypto`, `Script`, `Http`: Các bộ công cụ giả lập môi trường Android gốc của tiện ích & WebKit.
    *   `crypto.getRandomValues`: polyfill native (`JSCryptoJSBridge`) cho mọi executor.
*   **Thư viện dựng sẵn cho `load()`** (1.3.664): tên trong `JSBuiltInLibrary` (hiện chỉ `crypto.js` = CryptoJS 4.2.0 đóng gói ở `Sources/Resources/ExtensionLibraries/`) được app cấp khi tiện ích **không** mang file cùng tên; file của tiện ích luôn thắng (chủ ý khác hợp đồng chuẩn). Sau mỗi lần nạp `crypto.js` gắn phần native `AES.encryptGcm/decryptGcm`, `PBKDF2` (CommonCrypto) và `WordArray.random`. Bộ kiểm tra tĩnh không được báo thiếu file cho các tên này. Thêm thư viện dựng sẵn mới = thêm case vào `JSBuiltInLibrary` + file vào thư mục resource đó.

## 5.7. Vòng đời JSExecutor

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

## 5.12. Lưu path plugin vào downloadUrl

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

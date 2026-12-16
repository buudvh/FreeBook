# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1358] - 2026-12-16

### feat: phim ngắn nhiều tập (short drama) mở feed dọc — mỗi tập một trang, tự sang tập kế, nhớ tập + giây

Plan reels đợt P6 (Docs/Plans/2026-12-16-reels-short-feed.md mục 2 + điểm 8 mục 3, anh Bửu duyệt 16/12).

- Phim mà `detail` trả `format: "short"` (loại video) mở feed dọc mỗi tập một trang (`ShortDramaFeedSource`, bỏ dòng `section`): hết tập tự sang tập kế, tập cuối thì dừng; server = server đã nhớ của phim (`videoServer.<bookId>`, chỉ đọc), chưa có ⇒ track đầu; Lưu = lên Kệ; mục lục đọc từ máy thì gần cuối làm mới một lần, chỉ nối tập nguồn thêm ở cuối.
- Tập + giây ghi Lịch sử / tiến độ qua `ShortDramaLibraryRecorder` (`Services/Books/`, khuôn `ForumNewsLibraryRecorder`): `ReadingProgressStore.checkpoint`, video `currentChapterIndex` = tập, `currentChapterPage` = giây; ghi ngay khi đổi tập / đóng feed, còn lại mỗi 10 giây; hết tập ⇒ ghi tập kế từ 0. Tạo `Book` qua `ChapterContentRepository.saveChapterList`, lên Kệ qua `BookTransactionCoordinator.setOnShelf`.
- Lối vào: Kệ / Lịch sử / Bộ sưu tập ⇒ `BookContentDestination` (dấu ghim lúc tạo) ⇒ `ShortDramaRouteView` (màn giữ chỗ đen, feed trình bày đè lên, đóng feed thì đóng luôn; máy chưa có tập ⇒ lùi về màn xem phim; mở lúc máy ngang ⇒ xin dọc). Item danh sách có dấu ⇒ `ContentDetailRouter.openShortDramaIfMarked` mở thẳng feed. Phim chưa có dấu ⇒ màn xem phim, `detail` về thì `VideoWatchHandoffHost` chuyển sang feed (lần đầu màn xem hiện thoáng qua); dấu có sẵn ⇒ `markReady` chuyển trước khi tự phát; phim đang phát ở màn xem ⇒ dừng phiên, feed mở đúng tập + giây đang xem. Không chuyển khi phim đang chạy trong phiên lúc mở màn (hub / cửa sổ nhỏ), tự sang phim đề xuất, mục playlist, hoặc feed đang mở (màn xem của nút ⓘ).
- `VideoWatchShelfAdder` ghi dấu phim ngắn nhiều tập khi chi tiết về. Lượt mở lại lúc khởi động ⇒ feed dừng sẵn (`ShortFeedModel.startsPaused`). `ShortFeedPresenter` nhận nguồn tự dựng kèm `onUserClose` / `onGiveUp`; bỏ case `ShortFeedLaunch.Mode.drama` (từng log ❌).
- Feed: slot của một trang dựng lại (ra ngoài cửa sổ, phương án dự phòng) ⇒ tua lại tới giây mở nguồn trả lúc đó (trước chỉ tua lần đầu theo id). Màn giữ chỗ đóng trong lúc dựng feed ⇒ không mở feed; chạm đúp item có dấu không mở màn xem chồng lên feed.
- Ghi chú phân hệ `.claude/rules/comic-video.md` mục Feed reels.

Chưa build (máy Windows); `check_architecture.py` PASS.


- `BookDetailLoader.fetchDetail` ghi dấu phim ngắn nhiều tập (`ShortDramaBookStore.noteDetail`) theo `context.bookId` + tiện ích của snapshot. Trước đó chỉ màn xem phim và `VideoWatchShelfAdder` ghi: Chi tiết tải chi tiết rồi ghi cache chi tiết (5 phút), chạm tập ⇒ màn xem phim dùng cache, không gọi nguồn ⇒ không có dấu ⇒ phát ở trình phát thường, không chuyển sang feed.
- Ghi chú `.claude/rules/comic-video.md` mục Feed reels theo chỗ ghi dấu mới.

Chưa build (máy Windows); `check_architecture.py` PASS.

## [1.3.1357] - 2026-12-16

### feat: feed video ngắn có hàng chờ khi chạm item short ở danh sách, Khám phá và Tìm (nối trang theo data2)

Đợt P5 của plan reels (2026-12-16): chạm item `type: "short"` của tiện ích video ở ba nhóm màn mở feed dọc với cả hàng chờ, không chỉ một video, và feed tự tải thêm đúng hợp đồng "Short video feed".

- Danh sách (tab trang chủ Khám phá, Thể loại, Xem thêm): `PaginatedNovelLoader.shortFeedCursor` (chỉ đọc) = trang kế + `data2` trang vừa tải ⇒ `.listScript`; theo luật đi tiếp của `ShortFeedPager`, không theo `canLoadMore` (luật ≥ 10 mục / trang không hợp feed); token lặp, hết trang, mục Legado ⇒ `nil`. `DiscoveryNovelsLayoutView` chặn chạm item `short` (opt-in `shortFeedSourceName`) ⇒ `ShortFeedLaunch.list` với mọi item đang hiện + cấu hình bộ lọc danh sách đang dùng (`configJson` đọc được từ ngoài). Trang toàn màn của màn xem phim (`onSelectVideo`) giữ đổi phim tại chỗ.
- Khám phá: `ExploreRenderContext.onSelectInSection` + `scoped(to:items:token:)` — chạm item mang theo section chứa nó; section tự nạp bọc bằng section gốc (còn `script`) + mọi item đã nạp + `data2` khi là section cuối xếp dọc còn cuộn tiếp. `ExploreSectionsView` mở feed bằng `ShortFeedLaunch.explore` + `exploreContinuations` (section tự nối rồi `more` kiểu `list` từ trang 1). Sửa comment cũ "short mở chi tiết như thường" ở `ExploreItem` / `ExploreSectionsView`.
- Tìm: `SearchView+ShortFeed` (mới) + một dòng `.shortFeedListContext` ở `SearchView`. Tìm một nguồn ⇒ hàng chờ là kết quả của nguồn đó, nối trang bằng `searchPaging` (`.search`, từ khoá đã tìm, trang `pagesLoaded + 1`). Tìm tất cả nguồn ⇒ chỉ item `short` cùng tiện ích với mục chạm, không tự tải thêm. Mục chạm tra theo `ExtensionItemResult.id`; không thấy ⇒ feed một video như cũ.

## [1.3.1356] - 2026-12-16

### feat: chạm item short của tiện ích video mở feed dọc (router, ContentDetailLink, ngữ cảnh danh sách)

Plan reels đợt P4.
- `ContentDetailRouter.openIfVideo`: item `type: "short"` của tiện ích loại video ⇒ feed dọc một video (`ContentDetailRouter+ShortFeed`), không mở màn xem phim. Item `short` của tiện ích truyện / tranh vẫn mở Chi tiết như cũ.
- `ShortFeedListContext` (environment, `.shortFeedListContext(_:)`): màn danh sách đặt hàm dựng `ShortFeedLaunch` ⇒ `ContentDetailLink` chạm item `short` mở feed với cả hàng chờ và nguồn nối trang. Màn chưa đặt ⇒ feed một video.
- Màn xem phim của `VideoWatchPresenter` đang mở bên dưới (`hasOpenScreen`) ⇒ mở video ngắn ở màn xem thay cho feed. Nút ⓘ của feed đóng màn xem cũ trước khi mở màn mới, nên feed nằm trên sẽ bị đóng theo.
- Không thêm `onDismiss` cho `VideoWatchPresenter`: vỏ feed tự dò màn che đóng.

## [1.3.1355] - 2026-12-16

### feat: feed video ngắn dọc (reels) — bộ máy phát, màn vuốt, TTS dừng không tắt phiên khi feed phát

Plan `Docs/Plans/2026-12-16-reels-short-feed.md` (anh Bửu duyệt 16/12), đợt P2 + P3 + P7. Feed chưa có lối mở: chỗ chạm danh sách / Khám phá / Tìm (P4–P5) và phim ngắn nhiều tập (P6) là đợt sau.

- Bộ máy `Services/Video/ShortFeed/` gồm:
  - `ShortFeedModel` và các file `+Events`, `+Prefetch`, `+Lifecycle`, `+Actions`.
  - Bộ phân giải link: mục lục → tập đầu → server đầu → `track`, không mở Chi tiết. Track `webview` chỉ phân giải khi trang hiện.
  - Bộ nối trang theo `data2` / `more`.
  - Trình phát riêng `ShortFeedPlayerPool`: tối đa 3 `AVPlayer`, hạ còn 2 khi cảnh báo bộ nhớ. Feed không bao giờ dùng `VideoPlaybackSession.shared`.
  - Tải trước tuần tự, sau 250 ms đứng yên.
- Màn `Views/VideoPlayer/ShortFeed/`:
  - Vuốt dọc; chọn trang chờ cuộn dừng 150 ms.
  - Chạm để dừng / phát; chạm đúp hoặc nút lưu ⇒ lên Kệ (`VideoWatchShelfAdder`).
  - Nút ⓘ mở màn xem phim đè lên feed.
  - Vỏ UIKit `.overFullScreen`, chỉ dọc. Tự dò màn che để dừng và phát lại.
- Không ghi gì vào thư viện khi vuốt (không `Book`, không Lịch sử, không tiến độ).
- Không màn khoá, không phát nền, không PiP; rời app / khoá màn / bị che ⇒ dừng, quay lại chỉ phát nếu trước đó đang phát.
- Phim thường ở cửa sổ nhỏ chỉ bị tạm dừng, không thu cửa sổ.
- Feed tắt tiếng không đổi phiên âm thanh.
- Ngắt âm thanh lý do `appWasSuspended` bị bỏ qua; quay lại app thì bỏ chặn ngắt chưa có lượt kết thúc.
- Đóng feed bằng lối nào cũng dọn: cờ phát, khoá màn sáng, phiên âm thanh.
- `TTSAudioSessionController.deactivateUnlessVideoPlaying`: feed đang phát (`ShortFeedPlaybackFlag`) ⇒ giữ phiên âm thanh.
- Ghi chú feed ở `.claude/rules/comic-video.md`.
- Sửa ngày entry 1.3.1354 thành 2026-12-16.

## [1.3.1354] - 2026-12-16

### feat: detail đọc type / format, nhớ sách phim ngắn nhiều tập (chuẩn bị feed reels)

- `NovelDetailResult` thêm `type`, `format` (chữ thường, rỗng = tiện ích không ghi; Legado để rỗng) — `ExtensionManager.detail()` đọc hai khoá này của `detail.js`.
- `ShortDramaBookStore` (mới, `Services/Books/`): dấu theo sách "phim ngắn nhiều tập" — `format: "short"` và loại hiệu lực là video (`type` của detail, không ghi thì loại tiện ích). `UserDefaults` khoá `shortDramaBooks` (Backup tự gói), có lock + cache so lại bản lưu như `ForumNewsBookKindStore`.
- Đi theo truyện: đổi nguồn chép / xoá dấu (`BookSourceMigrator`), xoá truyện xoá dấu (`BookStorageManager+SideData`).
- Chưa có chỗ ghi / đọc dấu: các đợt sau của feed reels (màn xem phim chuyển sang feed dọc, Kệ / Lịch sử mở thẳng feed) dùng tới. Plan feed video ngắn dọc anh Bửu duyệt 2026-12-16.
- Chưa build (máy Windows), chưa thử trên máy.

## [1.3.1353] - 2026-12-15

### fix: Html và lưu trữ của tiện ích đúng hợp đồng (String(phần tử), lỗi trong forEach, xoá QC, cacheStorage, localConfig, UA máy tính)

- `String(phầnTử)`, `"" + phầnTử`, template literal ra `phầnTử.html()` đúng hợp đồng (trước ra chuỗi wrapper `[object …]`); document cũng `html()`; danh sách = `outerHtml()` native (SwiftSoup, nối xuống dòng như jsoup) gọi một lần qua cầu nối — `els == ''` của helper `$.Q` / `$.QA` cho kết quả như cũ. Tiện ích gọi được `els.outerHtml()`. Gắn bằng JS lên prototype ở `JSHtmlBootstrapScript` (giữ chặt bằng `__htmlPrototypes`).
- `Elements.forEach` / `map` viết lại bằng JS trên `size()` / `get(i)`: lỗi ném trong callback lan ra `try/catch` của tiện ích như JS thường (trước bị `exceptionHandler` nuốt, vòng lặp chạy tiếp, script "thành công" với dữ liệu thiếu); giữ tham số `(el, i, coll)`, thêm `thisArg`, `map` trả mảng JS thật.
- Bộ xoá quảng cáo lúc parse: `ad-container`, `ad-wrapper`, `ad-box`, `ads-box`, `ad-header`, `ad-footer`, `pop-ad`, `float-ad` khớp nguyên tên lớp (`div.ad-box`), không còn xoá nhầm `read-box`, `read-container`, `thread-header`, `head-wrapper`… Phần còn lại giữ nguyên.
- `select` khi có `:nth-child(2)` mà không khớp vẫn tự nới như cũ (bỏ đi, rồi đổi `:first-child`) — anh Bửu chọn giữ vì `leech_story_ext` dùng khoảng 124 chỗ; mỗi lần nới ra kết quả ghi log `🔎 [JSDom] nth-child(2) rỗng ⇒ nới: <selector cũ> → <selector dùng>` để biết tiện ích nào nên sửa selector.
- `cacheStorage` thành kho RAM dùng chung toàn app theo tiện ích (`ExtensionCacheStorageStore`, cùng namespace với `localStorage`): detail ghi thì toc / chap đọc được; an toàn đa luồng, trần 5 MB mỗi tiện ích (quá thì bỏ mục ghi cũ nhất), mất khi tắt app, không ghi đĩa; gỡ tiện ích thì xoá. Chưa có ⇒ `null`, giá trị `""` đọc ra `""`.
- `localConfig.getItem(key, defaultValue)` / `get(key, defaultValue)`: vẫn trả giá trị tiêm (cấu hình tĩnh + giá trị người dùng), không có ⇒ `defaultValue` nếu được truyền, không thì `null`; bỏ nhánh `this[key]` (`getItem("get")` từng trả về một hàm).
- `UserAgent.system()` theo chế độ máy tính của webview tiện ích (`desktopModeOverride ?? false`, đọc qua `WebContentPolicy` lúc dựng context): bật ⇒ UA máy tính của webview (`WebUserAgent.desktop`), tắt ⇒ UA iPhone như cũ.
- `JSDom.swift` 580 ⇒ 548 dòng (dưới baseline 555): `check_architecture.py` hết vi phạm có sẵn.
- Đợt rà hợp đồng tiện ích 2026-12-16 (anh Bửu duyệt). Chưa build (máy Windows), chưa thử trên máy.

## [1.3.1352] - 2026-12-15

### fix: trình duyệt ẩn của tiện ích đúng hợp đồng (launch 30 s, setUserAgent, block regex, putVariable)

- `browser.launch(url)` không ghi timeout chờ tối đa 30 s (trước 5 s), `waitUrl` không ghi timeout chờ tối đa 15 s (trước 5 s); trang tải xong sớm vẫn trả ngay.
- `browser.launch("")` / URL không dựng được / URL không có scheme (`"undefined"`, `" "`) không còn làm sập app: trả HTML rỗng, ghi log ❌.
- `browser.setUserAgent(ua)` đặt UA thật cho WKWebView của trình duyệt đó (trước chỉ ghi log), còn hiệu lực cho các lần launch / loadHtml sau; đi qua `WebContentConfigurator` nên UA tiện ích tự khai thắng UA mobile / máy tính; chuỗi rỗng ⇒ về UA mặc định.
- `browser.block(patterns)`: chặn khi mẫu nằm nguyên văn trong URL hoặc regex khớp trọn URL (cùng luật với `waitUrl`); mỗi lần gọi thay danh sách trước (trước: so chuỗi con, cộng dồn); mẫu khớp chuỗi rỗng không chặn gì; URL bị chặn vẫn vào `urls()` như cũ (`BrowserBlockList`).
- Hẹn giờ của lượt `launch` / `loadHtml` trước không còn cắt ngang lượt sau trên cùng trình duyệt (mỗi lượt một token). Lỗi -999 (điều hướng cũ bị thay) không còn trả HTML rỗng cho lượt đang chờ; -999 không có điều hướng thay (trang gọi `window.stop()`) ⇒ kiểm lại sau 150 ms, trang đã thôi tải thì trả DOM đang có.
- Kết quả `browser.callJs` vẫn là chuỗi nguyên thuỷ (6 file tiện ích của anh `JSON.parse` / `String(...)` kết quả), nhưng gọi được `.text()`, `.html()`, `.select()`, `.selectFirst()` như HtmlElement theo hợp đồng: getter trên String.prototype chỉ trả hàm với chuỗi trùng một trong 32 kết quả `callJs` gần nhất, mọi chuỗi khác vẫn thấy `undefined`; tiện ích tự gán `String.prototype.text` thì bản của tiện ích thắng.
- `browser.getVariable(tên)` đọc kho biến của trình duyệt (trước: `callJs(tên, 0)`); trang ghi vào kho bằng `_callNativeFunction(JSON.stringify(['putVariable', tên, giá trị]))`; kho xoá mỗi lần launch / launchAsync / loadHtml, chưa có ⇒ `undefined`. Chỉ cài cho `Engine.newBrowser` (browser dự phòng `fetch` và Legado không có); hàm không ghi đè / xoá được. Code mới ở `WebViewLoader+Contract`, `WebPageVariableStore`, `BrowserBlockList`, `JSExecutor+HiddenBrowser`.
- Đợt rà hợp đồng tiện ích 2026-12-16 (anh Bửu duyệt). Chưa build (máy Windows), chưa thử trên máy — ChillAudio TTS giờ chạy với UA Chrome máy tính nó tự đặt, cần nghe thử lại.

## [1.3.1351] - 2026-12-15

### fix: fetch của tiện ích đúng hợp đồng (header, bảng mã, json, lỗi mạng 504, Script.execute riêng)

- `options.headers` có giá trị số / bool ⇒ đổi thành chữ (`1` → "1", `true` → "true"); `null` / `undefined` / object chỉ bỏ header đó. Trước đây một giá trị không phải chữ làm ép kiểu cả từ điển thất bại ⇒ không gửi header nào (`JSExecutor.fetchHeaderFields`).
- `Http` builder: một hàm `headers` duy nhất (có tham số ⇒ gộp header, trả builder; không tham số ⇒ chạy request, trả header phản hồi). Trước có hai khoá `headers`, bản sau đè ⇒ `Http.get(url).headers({...}).string()` gửi request ngay và gãy chuỗi lệnh. Thêm `.timeout(ms)` và `.queries({...})` (luôn vào URL) để chuỗi mẫu của hợp đồng chạy được; `params` giữ cách cũ.
- `response.header(name)` không có header ⇒ `""` (trước `null`), tra không phân biệt hoa thường; `headers.get` cùng nghĩa.
- `res.headers` khoá viết thường theo hợp đồng; khoá viết như máy chủ gửi (`Content-Type`) và `get` là thuộc tính không liệt kê ⇒ code cũ đọc `headers["Content-Type"]` vẫn chạy, `JSON.stringify` / `for…in` chỉ thấy khoá viết thường.
- `text()` / `html()` giải theo `charset` của `Content-Type` khi giải chặt được (khai một byte mà thân là UTF-8 hợp lệ ⇒ UTF-8); không có `charset` hoặc giải hỏng ⇒ đoán như cũ (`JSFetchBodyDecoder`).
- `text(charset)` / `html(charset)`: bảng tên đầy đủ (bảng của app + IANA hệ thống, họ GBK = GB18030), giải lossy thay vì trả rỗng cả bài khi sai một byte; tên lạ ⇒ đoán như `text()`.
- `json()` thân rỗng ⇒ ném lỗi theo hợp đồng (trước ra `{}`).
- Không tới được máy chủ (URL hỏng, lỗi mạng, hết giờ) ⇒ `status: 504`, `ok: false`, `url: ""`, lý do giữ ở `statusText` (trước 400 / 500 / 408). Tự thử lại bằng browser ẩn và nút "Mở link lỗi" giữ nguyên điều kiện.
- `Script.execute(source, fn, input)` chạy trong `JSContext` riêng (cùng VM, không có helper lõi), tra hàm bằng biểu thức nên thấy cả `const` / `let` / `class`, không đè biến toàn cục của tiện ích (`JSExecutor+IsolatedScript`). Tham số đầu là tên file (`x.js` / chuỗi ngắn) hoặc không phải chuỗi ⇒ giữ đường cũ trong context tiện ích.
- `text()` / `html()`: header khai bảng mã khác UTF-8 (GBK, Big5, Latin-1, CP125x…, trừ UTF-16/32) mà thân là UTF-8 hợp lệ có byte ngoài ASCII ⇒ đọc UTF-8 như bản đoán cũ. Trước sửa này, JSON UTF-8 dưới header `charset=gbk` khai sai bị GB18030 giải chặt thành chữ sai (cặp byte UTF-8 hợp lệ trong GB18030); giờ mọi thân trước đây ra UTF-8 vẫn ra UTF-8, chỉ thân không phải UTF-8 mới giải theo header.
- `text()` / `html()`: header khai bảng mã một byte (ISO-8859-*, windows-125x, ASCII…) mà thân có byte ngoài ASCII và không phải UTF-8 ⇒ đoán như cũ (ra GB18030), không nhận Latin-1. Giải chặt một byte không bao giờ hỏng nên trước sửa này trang GBK / Big5 khai `ISO-8859-1` (mặc định Tomcat / Java) ra chữ hỏng.
- Header khai UTF-16/32 mà thân không có byte 0 và là UTF-8 hợp lệ ⇒ đọc UTF-8.
- `Script.execute`: engine riêng ném `ReferenceError` hoặc không thấy hàm (mã cào từ trang dùng `atob` / `console` / biến của tiện ích, vd `fuzzySign` của wikidich) ⇒ log `⚠️ [Script.execute] thiếu <tên> trong engine riêng ⇒ chạy lại kiểu cũ` rồi chạy lại bằng `eval` trong context tiện ích như bản cũ.
- `Script.execute` lỗi khác trong engine riêng ⇒ log `❌` kèm chữ lỗi, dòng, cột, stack và báo trace debug (`emitDebugException`), rồi ném như cũ (wrapper không ghi lại dòng `❌` lần nữa).
- `response.header("get")` / `headers.get("get")` trả `""` thay vì chính hàm `get` gắn trên map: chỉ trả giá trị là chuỗi.
- Đợt rà hợp đồng tiện ích 2026-12-16 (anh Bửu duyệt nhóm 1 + mục chọn thêm). Chưa build (máy Windows), chưa thử trên máy.

## [1.3.1350] - 2026-12-15

### fix: browser.callJs trả ngay khi kết quả là chuỗi, ChillAudio TTS đọc được

- Log anh Bửu 2026-12-16: ChillAudio TTS mỗi lượt mất ~11,7 giây (4 lần hỏi "xong chưa" cách nhau 1,1 s, rồi chờ cứng 2,1 s + 5,05 s), quá hạn 8 giây của TTS online ⇒ cả 4 lượt thử đều hụt, 46 giây sau báo lỗi. Máy chủ thật ra trả tiếng trong ~3 giây.
- Nguyên nhân: `callJs(script, waitTime)` của browser ẩn / hiện luôn chờ đủ `waitTime` sau khi lệnh chạy xong. Hợp đồng tiện ích coi `waitTime` là thời gian chờ tối đa: kết quả là chuỗi thì trả ngay, chỉ kết quả không phải chuỗi mới chờ hết hạn (như Android).
- Thêm `BrowserCallJsTiming.holdsResult`: chuỗi ⇒ trả ngay; không phải chuỗi (bấm nút trả `undefined`, phần tử DOM, số) ⇒ vẫn chờ hết `waitTime` như cũ. Áp cho `WebViewLoader` và `VisibleWebViewLoader`.
- Rà tiện ích của anh (leech_story_ext, tangcongcac_ext): chỉ hàm tìm kiếm jpxs123 / kanshuw / shuhaige có lệnh trả chuỗi kèm chờ (`innerHTML +=` rồi `browser.html()`) — giờ đọc trang sớm hơn, cùng giá trị.
- Tiktok TTS "Text too long": anh chốt app gửi nguyên đoạn ≤ `max_length` là đúng, lỗi do tiện ích khai 500 ⇒ sửa ở Cấu hình tiện ích, không đổi app. Ghi vào `.claude/rules/tts.md`; luật callJs ghi vào `.claude/rules/extensions-js.md`.
- Chưa build (máy Windows), chưa thử trên máy.

## [1.3.1349] - 2026-12-16

### feat: giải mã extension vBook định dạng mã hoá mới (v2) — header a7 e4 1d 02

- Anh Bửu: "thêm bộ giải mã mới có thể giải mã ext này" (ext `metruyenchu-app` từ `Darkrai9x/vbook-extensions`).
- Thêm `ExtensionScriptDecoderV2` (`Sources/Services/Extensions/Manager/ExtensionScriptDecoderV2.swift`): nhận header `a7 e4 1d 02`, xác thực HMAC-SHA256 (khoá dẫn xuất từ `pepper` + `source` + `author` + `nonce`), giải AES-256-CTR (counter = nonce, big-endian) rồi XOR stream mask (`maskSecret`), giải nén gzip/zlib nếu có, kiểm JS.
- Hằng số `pepper` / `maskSecret` / `infoPrefix = "vbook-src-v2"` trích từ `.rodata` của `libscript.so` (vBook 1.3.8), không phụ thuộc chứng thư APK.
- `ExtensionScriptDecoder.decrypt`: header `a7 e4 1d` + version `0x02` ⇒ gọi decoder v2; version khác vẫn ném `unsupportedFormatErrorCode` (-2) để UI báo "chưa đọc được". Nhánh v1 (AES-256-CBC) giữ nguyên.
- Đối chứng bằng Python trên 3 extension v2 thật: `metruyenchu-app` 10/10, `wikidich-app` 10/10, `gamomephim` 9/9 file giải ra JS hợp lệ; ext v1 `metruyenchu` vẫn giải bằng nhánh cũ.
- Chưa build (máy Windows), chưa thử trên máy.

## [1.3.1348] - 2026-12-15

### fix: hẹn giờ tắt đến giờ là dừng ngay, bỏ nhỏ dần 20 giây cuối (TTS, phim, nhạc)

- Anh Bửu: "Bỏ logic giảm âm lượng khi còn 20s. Đến giờ thì tắt luôn", xác nhận bỏ cả ba chỗ.
- Gỡ toàn bộ phần nhỏ dần thêm hôm 2026-12-15 (commit 4c3c6ac0): TTS hẹn theo phút (20 giây cuối), TTS hẹn theo chương (đoạn cuối của chương cuối), hẹn giờ phim / nhạc (20 giây cuối). Đến giờ / hết chương ⇒ tạm dừng ngay ở âm lượng bình thường, như trước 2026-12-15.
- Xoá `TTSManager+SleepFade.swift`; bỏ các móc ở `TTSManager` (nhịp đếm phút, chunk thành tiếng, dừng hẳn, âm lượng trình phát online), `TTSManager+SleepTimer` (trả âm lượng, bỏ câu Siri đang nhỏ lúc hết giờ), trường nhỏ dần của `TTSSleepTimerState` (giữ `chapterStopMark`), `NghiAudioPlayerQueue.setFadeVolume` / `fadeVolume`, `SiriTTSService.utteranceVolume`; `siriService` về lại `private`.
- `MediaSleepTimer` về đúng bản trước nhỏ dần (nhịp 1 s, không `onFadeVolume`); `VideoPlaybackSession+SleepTimer` / `AudioPlaybackSession+SleepTimer` không gán `player.volume` nữa.
- Giữ nguyên: "Hết N chương", dấu dừng cuối chương (phát tiếp sau khi dừng là sang chương kế), giao diện popup / sheet hẹn giờ.
- Chỉ đọc code, chưa build (máy Windows), chưa thử trên máy.

## [1.3.1347] - 2026-12-15

### fix: rule dịch chỉ có token được áp dụng, lưu rule không hợp lệ báo lỗi thay vì "Đã lưu"

- Anh Bửu: "Tôi muốn rule dịch chỉ có token không có ký tự cố định cũng được áp dụng. Ngoài ra có lỗi rule không hợp lệ không được lưu nhưng lại báo lưu thành công".
- Rule chỉ có token (`<ho><vp> = {1} {0}`, `<START><n> = …`): `NO_LITERAL_ANCHOR` hạ từ lỗi nặng xuống cảnh báo ⇒ rule được nạp và áp. Engine vốn có danh sách "luôn thử" (`QuickTranslationLiteralIndex.alwaysTry`) cho rule không có chữ cố định nên không thêm cơ chế mới; rule kiểu này thử ở mọi vị trí ⇒ nhiều rule thì dịch chậm hơn (chưa đo trên máy).
- Mẫu khớp được chuỗi rỗng (`<START>` đứng một mình, `(<n>)?`, mọi phần có `?`) thành lỗi nặng mới `ZERO_WIDTH_PATTERN`: matcher trả match dài 0 ⇒ nếu cho chạy, engine chèn bản dịch trước mọi chữ. Trước đây các mẫu này bị chặn nhờ `NO_LITERAL_ANCHOR`.
- Rule chỉ có `<any>` vẫn bị chặn (`ANY_WITHOUT_LITERAL`, không đổi).
- Lưu rule báo thành công dù rule bị bỏ: đường ghi file (`QuickTranslationRuleRecordStore.validRecords`) lặng lẽ bỏ dòng lỗi nặng (cần cho nhập file) rồi trả thành công. Nay `QuickTranslationRuleMutation` `.upsert` (lối lưu duy nhất của màn Sửa rule ở danh sách rule, panel Dịch Reader, truyện tranh) biên dịch riêng rule đó trước (`hardIssues`) ⇒ có lỗi nặng thì trả `.rejected`, không ghi. Màn Sửa rule giữ nguyên + dòng đỏ "Lưu thất bại: rule có lỗi …", toast "Rule không hợp lệ, chưa lưu — MÃ: lời" (bỏ "dòng 1" vì số dòng của bản biên dịch riêng không phải dòng file).
- Trang Hướng dẫn viết rule (`QuickTranslationRuleGuide`) + `translation.md` sửa theo. Rule chỉ có token đã bị bỏ khỏi file ở lần lưu trước không tự hiện lại.
- Chỉ đọc code, chưa build (máy Windows), chưa thử trên máy.

## [1.3.1346] - 2026-12-15

### fix: lọc name local — tên kiểu Latin chỉ bỏ tiền tố / hậu tố dài nhất, không cắt đôi danh xưng (梅婶婶 ra "Mem thẩm")

- Anh Bửu gửi ảnh màn Sửa từ: 梅婶婶 ra "Mem thẩm" (nhãn "đoán") trong khi hàng Hậu báo ● 婶婶 · thẩm thẩm đang dùng; 贝集团 phía sau ra "Beset Đoàn".
- Nguyên nhân: bước tên kiểu Latin (`LocalNameFilterProperNames.latinAffixed`) chạy trước bước danh xưng và đòi lõi ≥ 2 chữ nên chỉ thử hậu tố dài tới `số chữ − 2`. Name 3 chữ không bao giờ thử 婶婶, lùi về 婶 nằm trong nó ⇒ lõi 梅婶; bật "Nới" (½ số chữ là chữ phiên âm — 梅 có trong bảng) ⇒ mô hình đoán "Mem".
- Sửa: mỗi phía chỉ thử mục **dài nhất** khớp (`longestMatchingLength`), không lùi về mục ngắn nằm trong nó; mục dài nhất để lõi < 2 chữ ⇒ phía đó coi như không có, name đi tiếp đường danh xưng / đuôi thường ⇒ "Mai thẩm thẩm".
- `rulesVersion` 7 ⇒ 8: mọi gói name tạm ghép lại nghĩa một lần (nghĩa đã sửa tay giữ).
- Bản Python tham chiếu (`name_meaning.py`, `latin_affixed`, bản cũ `name_meaning_before_longest_affix.py` — thư mục chỉ ở máy) sửa trước: 10 truyện × (Latin, Latin + Nới) — 1.887 hàng, 0 hàng đổi nghĩa; thử riêng 梅婶婶 / 贝集团 ⇒ không còn cắt đôi, 古赫密斯语 vẫn "cổ Hermes ngữ".
- Chưa build tại chỗ (Windows), chưa thử trên máy.

## [1.3.1345] - 2026-12-15

### fix: trình duyệt — hỏi trước khi cài tiện ích / nhập giọng vtts từ file tải về, khung con không tự tải file

- Lỗi an ninh: trang web nào cũng cài được (hoặc âm thầm thay) một tiện ích JS mà không cần chạm — `location.href = 'x.zip'` hay iframe có link `download` là đủ, vì zip có `plugin.json` được cài thẳng và `upsertExtension` ghi đè tiện ích cùng `packageId`.
- Anh Bửu chọn "Hỏi trước khi cài": zip có `plugin.json` ⇒ đọc gói ở thư mục tạm, không cài (`ExtensionZipImporter.preview`), rồi hỏi "Cài tiện ích <tên>?" — dòng phụ `packageId · vN`, thêm "Thay bản vM đang cài." nếu đã có. Huỷ ⇒ bỏ file, không đưa vào Kệ. Zip không phải gói tiện ích vẫn về Kệ như cũ.
- Cách đọc `plugin.json` của `installFromLocalZip` tách thành `ExtensionLocalManifest` dùng chung, để hộp hỏi hiện đúng tên / `packageId` / phiên bản mà bước cài ghi.
- Giọng `.vtts` cũng hỏi trước: "Nhập giọng <tên>?"; trùng tên một giọng tự nhập đang có thì hộp hỏi nói rõ là thay.
- Anh Bửu chốt file `.fbbackup` giữ cách đã làm: hỏi "Thêm bản sao lưu này?" rồi chỉ thêm vào danh sách, không khôi phục ngay. Ba hộp hỏi (tiện ích, giọng, sao lưu) dùng chung một khuôn `askBeforeWriting`: trình duyệt đã đóng / không hiện được hộp hỏi ⇒ bỏ file kèm toast; bấm Huỷ ⇒ bỏ file.
- Truyện / phim vào Kệ vẫn tự nhập, không hỏi.
- `shouldPerformDownload` chỉ nhận ở khung chính (`targetFrame?.isMainFrame == true`): iframe không còn tự phát lượt tải.
- Phân loại file tải xong chạy ngoài main (`Task.detached`) — dò zip đọc tới 4 MB cuối file.
- Dải tiến độ: máy chủ chưa báo dung lượng thì ghi "0 KB" thay vì "Zero KB" (`allowsNonnumericFormatting = false`).
- Tên file tải về cắt thêm theo byte (cả tên ≤ 240 byte UTF-8): tên chữ Hán dài (120 chữ × 3 byte) vượt giới hạn 255 byte của tên file nên lượt tải hỏng.

## [1.3.1344] - 2026-12-15

### fix: diễn đàn & tin tức — sửa lỗi soát mã đợt ảnh / video: bù cuộn khi chèn trang ẩn hết, cache riêng cho trình xem ảnh, gộp log ảnh lỗi, tải ảnh không chép từng byte

- Sửa theo lượt soát mã nhánh đợt diễn đàn & tin tức (kế hoạch 2026-12-15), anh Bửu nhờ qua phiên điều phối.
- `ForumThreadSession`: `prependToken` chỉ tăng khi chèn trang trước làm **thêm hàng hiện ra** (so `rows.count` trước / sau `accept`). Trước: đang "Chỉ xem chủ thớt" mà trang trước không có bài chủ thớt vẫn tăng ⇒ `ForumPrependScrollKeeper` bật 0,8 s, một lần đổi cao khác (ảnh dưới màn từ ô chờ 180pt sang cỡ thật) bị cộng vào offset ⇒ chỗ đọc nhảy.
- `RichImageLoader`: bản trình xem ảnh (`fullPixelWidth`) ở `NSCache` riêng 40 MB (`viewerCostLimit`) và kẹp ở `viewerMaxPixels` 9,5 MP (≈ 2,5 × màn iPhone lớn nhất) thay vì 16 MP trong cache cột 64 MB — trước mở một ảnh 12–16 MP là đẩy hết ảnh cột ra, đóng trình xem các hàng tải lại; `TabView` giữ trang hai bên nên 2–3 ảnh cỡ này cùng lúc. Lưu / chia sẻ từ trình xem cũng dùng bản này (≤ 9,5 MP).
- `RichImageLoader`: khoá gộp log `❌ [RichImage]` = host + lý do, số byte chuyển sang phần mô tả (trước mỗi ảnh SVG / hỏng một dòng `❌`, ghi cả khi tắt log). Tải dạng dòng byte gom vào `[UInt8]` đặt sẵn dung lượng, chỉ chép sang `Data` ở mốc dò cỡ và một lần cuối (trước `Data.append` từng byte). Bỏ hằng `glyphPixelWidth` không ai dùng, doc ghi đúng: ảnh cỡ chữ giải mã theo bề ngang cột.
- `RichRemoteImage`: ảnh đã trong bộ nhớ mà kho cỡ chưa có ⇒ khung lấy tỉ lệ của chính ảnh (lúc dựng và nhánh trả sớm của `load`), không vẽ ảnh trong ô chờ 180pt.
- `ForumNewsTTSProvider.forumScript`: chỉ xem chủ thớt mà bài chủ thớt của trang chỉ có ảnh / video ⇒ báo "Trang N: bài chủ thớt không có chữ để đọc." (trước báo nhầm "không có bài chủ thớt").
- `RichQuoteBlockView`: trước khi đo, chỉ trích dẫn chữ quá `foldLength` (`assumesLong`, `RichBlockView` tính) mới vẽ sẵn mờ + hàng "Xem thêm"; trích dẫn `data-fold` ngắn hơn chỉ cắt ở cao gập, đo ra dài mới thêm hàng ⇒ không còn co lại một lần sau `onAppear`.
- `.claude/rules/extensions-js.md`: dòng đoạn diễn đàn / tin tức đổi "hợp đồng …" sang "hợp đồng tiện ích" (bỏ chữ repo cấm).
- Rủi ro: ảnh lưu từ trình xem nay ≤ 9,5 MP (ảnh gốc lớn hơn bị thu nhỏ khi lưu); trích dẫn `data-fold` 4–8 dòng thêm hàng "Xem thêm" sau lần đo đầu (cao thêm một hàng).
- Chưa build (Windows), chưa thử máy.

## [1.3.1343] - 2026-12-15

### fix: công tắc DNS mã hoá của nguồn bỏ cảnh báo kết quả không dùng

- Lỗi agent soát mã tìm ra (việc "màn lỗi của nguồn gợi ý bật DNS mã hoá", commit b397c099): `ExtensionEncryptedDNSToggle.save` đổi sang trả `Bool` ⇒ `MainActor.assumeIsolated { Self.save(...) }` trả `Bool` mà không ai dùng ⇒ trình biên dịch cảnh báo "result unused" (`@discardableResult` của `save` không phủ được kết quả của `assumeIsolated`).
- `ExtensionEncryptedDNSToggle.swift`: `_ = Self.save(...)` trong closure. Không đổi hành vi.
- Chưa build (Windows).

## [1.3.1342] - 2026-12-15

### fix: khôi phục sao lưu xong, thứ tự nhóm ghim trên Kệ có hiệu lực ngay

- Lỗi agent soát mã tìm ra (việc "Kệ sách — kéo thả tự xếp nhóm truyện đã ghim", commit cdfc5cea): `PinnedBookOrderStore` chỉ đọc `UserDefaults` lúc khởi tạo; khôi phục sao lưu ghi khoá `shelfPinnedOrder` ở bước khôi phục cài đặt cuối ⇒ người dùng ghim / bỏ ghim / xếp / xoá truyện trước khi mở lại app thì `update()` ghi thứ tự cũ trong RAM đè lên bản vừa khôi phục (mất hẳn). Đường dự phòng `BackupLibraryWriter` (`setPinned`) cũng ghi thứ tự cũ trước bước khôi phục cài đặt.
- `PinnedBookOrderStore.reloadFromDefaults()` (mới): đọc lại khoá vào RAM, đổi thì tăng `revision` ⇒ Kệ vẽ lại theo thứ tự vừa khôi phục.
- `BackupRestoreWorker.run`: gọi nó trong khối `MainActor.run` có sẵn sau bước khôi phục cài đặt + cấu hình (cạnh lệnh báo `extensionDidUpdate`) — thêm đúng một dòng, file chạm trần 400 dòng.
- Như các khoá cài đặt khác, bản trong sao lưu ghi đè thứ tự ghim của máy đang khôi phục; truyện đang ghim mà không có trong bản đó đứng sau các truyện có thứ tự (theo đọc gần nhất).
- Chưa build (Windows), chưa thử máy.

## [1.3.1341] - 2026-12-15

### fix: Đổi nguồn truyện đang ghim thì truyện mới cũng ghim, đứng đúng chỗ cũ

- Lỗi agent soát mã tìm ra (việc "Kệ sách — kéo thả tự xếp nhóm truyện đã ghim", commit cdfc5cea): `BookSourceMigrator.copyBookScopedSettings` chép vị trí thứ tự (`PinnedBookOrderStore.copyPosition`) nhưng truyện mới tạo do Đổi nguồn không bao giờ được ghim (không chỗ nào trong `Services/Download/SourceChange/` đặt `isPinned`); ghim lại thì `setPinned` thấy `wasPinned == false` ⇒ `moveToFront`, vị trí đã chép mất tác dụng. Thân commit cũ hứa "ghim lại thì đứng đúng chỗ" là sai.
- `BookTransactionCoordinator.inheritPinnedState(from:to:in:)` (file mới `+SourceChangePin`): truyện cũ đang ghim ⇒ truyện đích đang ở kệ mà chưa ghim được ghim, rồi `copyPosition` chen nó ngay sau truyện cũ (truyện cũ bỏ khỏi thứ tự ở lượt dọn ⇒ truyện mới đứng đúng chỗ cũ). Truyện đích đã ghim sẵn (dùng lại truyện có sẵn) ⇒ giữ ghim và chỗ của nó.
- `BookSourceChangeCoordinator.run` gọi nó ngay sau khi ghi mốc `.committed` (sau mốc chốt nên không phải lùi; truyện cũ còn trong CSDL tới lượt dọn ~1,2 s sau); lỗi ⇒ log ❌. Bỏ lời gọi `copyPosition` ở `BookSourceMigrator.copyBookScopedSettings` (lúc đó truyện mới chưa ghim; `removeBookScopedSettings` vẫn bỏ thứ tự của truyện bị xoá).
- `PinnedBookOrderStore.copyPosition`: bỏ mục cũ còn sót của truyện mới trước khi chen; truyện cũ chưa có thứ tự ⇒ truyện mới cũng không (cùng xếp theo đọc gần nhất như truyện cũ).
- Rủi ro: nhánh không ghi được mốc chốt (giữ cả hai truyện) không ghim truyện mới — như trước.
- Chưa build (Windows), chưa thử máy.

## [1.3.1340] - 2026-12-15

### fix: tốc độ tải vẫn hiện ước tính khi tải chậm hơn một chương mỗi 90 giây

- Lỗi agent soát mã tìm ra (việc "tab Tải hiện tốc độ tải và thời gian còn lại", commit 3d507ce0 + e7e68ce3): cửa sổ 180 s cắt cứng cả lúc ghi lẫn lúc đọc mà cần ≥ 3 mẫu ⇒ tác vụ chậm hơn ~1 chương / 90 s (vd truyện tranh ~100 s / chương) không bao giờ đủ 3 mẫu trong cửa sổ ⇒ không hiện ước tính suốt lượt tải; nhánh "~N chương/giờ" chỉ còn xuất hiện ở ~0,67–1 chương/phút.
- `DownloadRateEstimator.windowed` (mới, dùng ở cả `record` lẫn `estimate`): bỏ mẫu cũ hơn 180 s nhưng **luôn giữ** 3 mẫu mới nhất. Tác vụ nhanh vẫn trung bình trên 3 phút gần nhất; tác vụ chậm trung bình trên 3 mẫu cuối (mô phỏng 100 s / chương: từ chương thứ 2 hiện "~36 chương/giờ").
- Rủi ro: tác vụ chậm dùng mẫu cũ hơn 3 phút ⇒ tốc độ đổi chậm hơn khi nguồn nhanh / chậm lại.
- Chưa build (Windows), chưa thử máy.

## [1.3.1339] - 2026-12-15

### fix: giọng riêng theo truyện không ghi đè giọng VieNeu chung, theo giọng nhân bản đổi tên / xoá; hẹn phút không to lại khi sang chương

- Session điều phối nhờ sửa 3 lỗi + 2 điểm nhỏ do agent soát mã tìm ra trên hai commit hẹn giờ / giọng riêng theo truyện.
- B1 `TTSManager+VieNeuVoice.selectVieNeuVoice`: trình đọc chưa là VieNeu thì sao khoá VieNeu (giá trị chung) vào bản dự phòng **trước** khi ghi lựa chọn. Trước đó bản sao chạy trong `tool.didSet`, sau khi lựa chọn mới đã ghi ⇒ đang nghe truyện có giọng riêng (trình đọc vtts) mà chọn giọng VieNeu / lưu giọng nhân bản thì rời truyện giọng VieNeu chung thành giọng vừa chọn.
- B2 `TTSBookVoiceStore.retargetVieNeuVoice` (mới), gọi từ `VieNeuCustomVoiceActions`: đổi tên / xoá giọng Nano tự tạo ⇒ mọi bản riêng `nano:<tên cũ>` và bản dự phòng khoá chung (`vieneuSelectedVoice`, `vieneuVoice`) chuyển sang tên mới / giọng mặc định; xoá giọng Turbo tự tạo ⇒ `turbo:` (giọng mặc định của manifest) như lựa chọn đang lưu. Trước đó nghe truyện có bản riêng ghi lại tên cũ vào khoá chung (engine xin giọng không còn), hoặc rời truyện trả tên cũ.
- B3 `TTSManager+SleepFade`: hẹn theo phút không làm lại vệt nhỏ dần khi chỉ số chunk lùi (sang chương kế phát từ chunk 0) và vùng luôn 20 s theo thời gian. Trước đó sang chương khi còn 8 s ⇒ âm lượng nhảy từ ~0,16 về 1 rồi nhỏ lại. Hẹn theo chương giữ luật tua lùi ⇒ làm lại.
- `TTSBookVoiceStore.setProfile`: literal từ điển nhiều kiểu thêm `as [String: Any]` (gán vào `Any?`).
- `TTSManager+BookVoice`: rời giọng riêng vì dừng hẳn (1,5 s sau khi dừng) không nạp sẵn engine offline — huỷ lượt nạp sẵn `tool.didSet` vừa hẹn, không hẹn thêm khi giọng đổi (trước đó có thể nạp Nano ~63 MB / Turbo ~188 MB lúc không phát gì, có khi ở nền). Tắt công tắc / bấm nghe vẫn nạp sẵn như cũ.
- Rủi ro: lần bấm nghe đầu sau khi rời truyện vì dừng hẳn mà trình đọc chung là offline sẽ nạp engine lúc đó (chậm hơn một nhịp); hẹn phút bắt đầu nhỏ dần muộn (phát tiếp khi còn < 20 s) thì âm lượng hạ ngay xuống mức của thời gian còn lại.
- Chưa build (Windows), chưa thử máy.

## [1.3.1338] - 2026-12-15

### fix: phim — tự bỏ qua kết thúc rồi sang tập kế thì báo ngay khi tập mới phát

- Soát lại việc "Tự bỏ qua mở đầu / kết thúc" (1.3.1316): tự bỏ đoạn kết thúc khi phim đang phát ⇒ `advanceAfterEpisodeEnded` thay item lúc `AVPlayer` còn phát nên không có `.paused` ⇒ `wasPlaying` vẫn `true` ⇒ lần `.playing` đầu của tập mới bỏ qua khối bắt đầu phát: dòng "Đã bỏ qua kết thúc tập trước" không hiện, nằm chờ tới lần tạm dừng / phát tiếp sau đó mới hiện lạc chỗ; playlist cũng không nhận `videoItemDidStartPlaying`.
- `VideoPlaybackSession+AutoSkip`: sau khi sang tập, nếu đã nạp tập mới của chính phim này (`loadGeneration` đổi — đi tập kế thường hoặc playlist cùng phim) ⇒ hạ `wasPlaying` và đặt dòng báo (cả chế độ playlist cùng phim, trước chỉ đặt khi không ở playlist). Playlist sang phim khác: `open` của phim đó tự dựng lại trạng thái, không báo.
- Còn để ngỏ (hiếm): ở playlist, người dùng vừa bấm mục khác (phim đó đang mở) hoặc playlist vừa bị xoá đúng lúc tới đoạn kết thúc ⇒ không sang, đoạn đã tính là đã xử lý nên phát hết đoạn đó không có chip.
- Chưa build được (Windows). Chưa thử trên máy.

## [1.3.1337] - 2026-12-15

### fix: diễn đàn & tin tức — trích dẫn dài gập đúng 3 dòng mờ dần, hàng "Xem thêm" riêng không đè chữ

- Anh Bửu: "nút xem thêm trong diễn đàn cho nội dung nhìn khá khó chịu" — duyệt kiểu A (kế hoạch 2026-12-15, việc D). Trước: khung gập `fontSize × 6` (108pt ở cỡ 18 ⇒ cắt nửa dòng thứ 5), nút "Xem thêm ⌄" overlay góc dưới trái có nền đè lên chữ, mở ra nút `offset(y: 22)` + đệm 22pt nhảy xuống.
- `RichQuoteBlockView` (mới): gập cao đúng 3 dòng trọn theo phông / cỡ / giãn dòng đang dùng (3 dòng + 2,5 khoảng giãn — đường cắt rơi vào khe giữa dòng 3 và 4); ~1,25 dòng cuối mờ dần bằng mask (nền thẻ mờ nên không phủ màu lên chữ). Dưới nội dung là hàng riêng: kẻ mảnh `secondaryColor` mờ, "Xem thêm" + chevron xuống căn giữa, 0,8× chữ, nửa đậm, màu link, cả hàng là vùng chạm cao 36; mở ra hàng ở cuối khối, đổi "Thu gọn" + chevron lên — không offset, không đệm nhảy. Nội dung dựng đủ cao rồi mới cắt (ảnh trong trích dẫn không bị ép vào khung gập); đo được không quá 3 dòng rưỡi (`data-fold` ngắn) ⇒ không gập, không có hàng. Giữ ngưỡng gập (`foldLength`, `data-fold`), vạch trái 3pt, nền thẻ.
- Thu gọn khi đầu khối đã trôi lên khỏi màn: `RichQuoteRevealAction` (môi trường `richQuoteReveal`, mới) — `ForumThreadContentView` / `NewsArticleContentView` gắn theo hàng: hàng chứa trích dẫn là hàng đầu màn hình (`scrollPosition`) ⇒ `scrollTo` đầu hàng trước rồi mới gập; log `📜 [ForumScroll] Thu gọn trích dẫn ⇒ cuộn về đầu …`. Ngoài hai màn đọc (bình luận, chữ ký) chỉ gập.
- `RichBlockView.quoteBlock` gọi `RichQuoteBlockView`; bỏ `@State isExpanded`. Áp chung diễn đàn + tin tức.
- `.claude/rules/extensions-js.md`: thêm một câu về khối trích dẫn mới.
- Rủi ro: trích dẫn mở đầu bằng tiêu đề / trích dẫn lồng / nhiều đoạn ngắn thì đường cắt chỉ gần đúng (phần mờ che); màn bài báo chừa chỗ header bằng hàng trống (không `contentMargins`) nên cuộn về đầu khối đặt khối sát mép trên, dưới header — như mọi lần cuộn tới khối của màn này; mask trên chữ bôi đen được (UITextView) cần xem trên máy.
- Chưa build (Windows), chưa thử máy.

## [1.3.1336] - 2026-12-15

### docs: ghi chú phân hệ diễn đàn & tin tức theo đợt khung ảnh / video cố định, chỉ xem chủ thớt, trình xem ảnh vuốt

- `.claude/rules/extensions-js.md`: đoạn "Khung đang phát đứng yên" (bộ neo `RichInlineVideoAnchor`, `richInlineVideoContent()`, `RichImageCache`) đã cũ — các type đó đã gỡ, làm theo sẽ không biên dịch. Thay bằng mô tả hàng lười theo khối `ForumThreadRow`, khung cỡ cố định `RichMediaFrame` (cỡ khai → `RichImageSizeStore` → ô chờ đổi một lần), `RichImageLoader`, chỉ xem chủ thớt + tạm dừng quét, nhảy tới bài gốc, trình xem ảnh vuốt ngang.
- `.claude/rules/comic-video.md`: đích cuộn của chủ đề nay là các hàng của bài (đầu bài / khối / cuối bài).
- Không đổi code.

## [1.3.1335] - 2026-12-15

### fix: diễn đàn — Danh sách trang chạm trang đã tải không bỏ các trang khác khi đang chỉ xem chủ thớt

- Lỗi do commit "Chỉ xem chủ thớt" gây ra (tự rà lại diff): lọc chủ thớt bật, chạm ở "Danh sách trang" một trang đã nằm trong dãy mà trang đó không có bài chủ thớt ⇒ rơi xuống `open(pageIndex:)`, bỏ mọi trang đã tải và tải lại từ trang đó.
- `ForumThreadSession+Pages.jump(toPage:)`: trang trong `firstLoadedPage...lastLoadedPage` ⇒ chỉ cuộn tới bài đang hiện đầu tiên từ trang đó trở đi (không có ⇒ bài hiện cuối cùng); trang ngoài dãy mới dựng lại dãy.
- `ForumNewsReaderScreen+Images`: `import SwiftUI` (file gán `@State` của màn).
- Chưa build (Windows), chưa thử máy.

## [1.3.1334] - 2026-12-15

### feat: diễn đàn & tin tức — trình xem ảnh vuốt ngang qua mọi ảnh, đếm "3/12", lưu vào Ảnh, chia sẻ

- Anh Bửu (kế hoạch 2026-12-15 mục 21, phần C): trình xem ảnh chỉ nhận một ảnh; muốn vuốt qua ảnh của cả bài / chủ đề, có số thứ tự, lưu và chia sẻ.
- `RichImageGallery` (mới, `Services/RichContent/`): bộ ảnh **khối** theo thứ tự (`.image`, `.gallery`, đệ quy trích dẫn / danh sách; bỏ ảnh cỡ chữ và chữ ký), mỗi ảnh kèm header của bài chứa nó, bỏ trùng URL; ảnh chạm không có trong bộ (ảnh to cạnh chữ) ⇒ bộ một ảnh.
- `ForumNewsReaderScreen+Images` (mới): chủ đề ⇒ ảnh các bài đang hiện (chỉ xem chủ thớt thì chỉ bài chủ thớt); bài báo ⇒ bìa rồi ảnh nội dung. `imageTarget` đổi sang `RichImageGallery`; `ForumNewsMediaTarget` còn cho âm thanh.
- `RichImageViewer` viết lại: `TabView(.page)` vuốt ngang; thanh trên "3/12" (bộ nhiều ảnh), Lưu (`BrowserPhotoSaver`, quyền chỉ thêm ảnh có sẵn ở `project.yml`; toast "Đã lưu ảnh vào Ảnh" / lỗi kèm `❌` log), Chia sẻ (`ShareSheet` trong `.sheet`, không `ShareLink`), ✕. Lưu / chia sẻ lấy bản đủ cỡ qua `RichImageLoader` (chưa tải xong thì chờ chung lượt tải của trang; nút vòng xoay + khoá tới khi xong).
- `RichZoomableImagePage` (mới): một trang — chụm 1×–5×, chạm đúp 1× / 2,5×; kéo dời chỉ bật khi đang phóng (ở 1× cú vuốt ngang về `TabView`); rời trang ⇒ về 1×.
- Rủi ro: ảnh lưu là bản giải mã lại (kẹp 16 MP / cạnh 8192), không phải tệp gốc; chủ đề rất nhiều ảnh ⇒ `TabView` nhiều trang (trang chỉ tải ảnh khi hiện).
- Chưa build (Windows), chưa thử máy.

## [1.3.1333] - 2026-12-15

### feat: diễn đàn — công tắc "Chỉ xem chủ thớt", TTS chỉ đọc chủ thớt, dừng quét sau 3 trang không có bài chủ thớt

- Anh Bửu (kế hoạch 2026-12-15 mục 21, phần C): lọc bài theo chủ thớt (`is_op`) ở ngăn kéo ⋯, bật thì TTS chỉ đọc chủ thớt, và chặn tải trang dây chuyền khi lọc.
- Ngăn kéo ⋯ của chủ đề: công tắc "Chỉ xem chủ thớt" (`SideDrawerToggleRow`, theo phiên màn — không lưu).
- `ForumThreadSession`: `showsOnlyOP` + `visibleItems` (bài đang hiện); `rows` dựng từ `visibleItems`. Bật / tắt ⇒ dựng lại hàng và cuộn tới bài hiện được đầu tiên từ bài đang đọc trở đi (không có ⇒ gần nhất phía trước). `itemAppeared` / `noteVisibleItem` xét trên bài đang hiện (bài cuối dãy có thể đang ẩn).
- Chống tải dây chuyền: lọc mà trang vừa nối không có bài chủ thớt ⇒ đếm; 3 trang liền ⇒ `scanPaused` (thôi tự nối — trước đó chân `LoadMoreFooter` còn trên màn bắn lại mỗi trang, quét hết chủ đề); chân danh sách thành hàng "Đã quét tới trang X · Tải thêm"; bấm ⇒ `loadNext(userInitiated: true)` bỏ tạm dừng, đếm lại. Trang có bài chủ thớt ⇒ đếm về 0. TTS đọc sang trang chưa tải cũng nối bằng `userInitiated`.
- Các trang đã tải không có bài nào đánh dấu chủ thớt ⇒ dòng gợi ý "… nguồn có thể không ghi chủ thớt".
- TTS: `ForumNewsTTSProvider(onlyOP:)` lấy theo công tắc lúc bấm Nghe; `forumScript` dùng chung cho trang màn đã tải và trang tự tải; trang không có bài chủ thớt ⇒ một dòng "Trang N: không có bài chủ thớt." (`ForumNewsTTSScript.notice`) thay vì chương rỗng (TTS bỏ qua chương rỗng kèm toast lỗi). Theo câu đọc cuộn tới bài trong `visibleItems`.
- `ForumThreadSession+Pages` (mới): `totalPages`, `pageTitle`, `listedPageCount`, `jump(toPage:)` (cuộn tới bài **đang hiện** đầu trang, qua `follow`), `libraryItem` chuyển ra để file chính dưới 400 dòng.
- Rủi ro: đổi công tắc lúc đang nghe chỉ áp từ lần bấm Nghe sau (chữ trang đã nạp vào TTS không đổi giữa chừng); nguồn không ghi `is_op` thì bật lọc chỉ còn dòng gợi ý + hàng "Tải thêm".
- Chưa build (Windows), chưa thử máy.

## [1.3.1332] - 2026-12-15

### feat: diễn đàn — chạm "↪ trả lời #tầng" nhảy tới bài gốc

- Anh Bửu (kế hoạch 2026-12-15 mục 21, phần B): dòng "↪ trả lời #tầng" ở đầu bài trước chỉ là chữ.
- `ForumThreadSession+ReplyJump` (mới): `jumpToReplyTarget(of:)` tìm bài có tầng trùng tầng được trả lời trong các trang đã tải (bỏ `#` + khoảng trắng hai phía rồi so; trùng nhiều bài ⇒ bài gần nhất phía trước bài đang đọc), có ⇒ `follow(itemId:)` (cuộn tới hàng đầu bài, đường cuộn sẵn có `scrollTarget`); trả `.scrolled` / `.hidden` (bài gốc bị ẩn — chuẩn bị cho "Chỉ xem chủ thớt") / `.notLoaded`.
- `ForumPostHeaderRow`: dòng trả lời có tầng thành nút (màu link, gợi ý trợ năng "Tới bài #N"); không có tầng giữ chữ thường.
- `ForumThreadContentView`: chưa tải ⇒ toast "Bài ở trang khác"; đang ẩn ⇒ toast "Bài gốc đang ẩn (chỉ xem chủ thớt)".
- Rủi ro: nguồn ghi tầng khác dạng giữa `floor` và `reply_to_floor` (vd "12楼" với "12") sẽ không khớp ⇒ toast "Bài ở trang khác".
- Chưa build (Windows), chưa thử máy.

## [1.3.1331] - 2026-12-15

### refactor: diễn đàn & tin tức — video tại chỗ khung cỡ cố định, gỡ bộ neo khung video cũ

- Anh Bửu (kế hoạch 2026-12-15 mục 8, phần A bước 3): video phát tại chỗ làm bài tự trôi / khung nhảy; anh duyệt gỡ các vá cũ không còn cần sau tái cấu trúc.
- `RichInlineVideoView`: thân là `RichMediaFrame` (khung tỉ lệ đã chốt theo `src` ở bước 1 — `Color.clear.aspectRatio` + lớp phủ) ⇒ poster tải về, bấm ▶ (mặt phát + điều khiển), "Đang phát toàn màn" đều nằm trong lớp phủ, không đổi được cỡ khung. Vẫn mỗi lúc một video (`RichInlinePlaybackCenter`), toàn màn chỉ qua `RichFullscreenVideoPresenter`; log "Bấm ▶ phát tại chỗ" ghi tỉ lệ khung thay cờ neo.
- Gỡ `RichInlineVideoAnchor` (1.3.1296–1297: đo khung đang phát và bù `contentOffset` khi ảnh phía trên video **trong cùng bài** tải xong, vì `scrollPosition` chỉ giữ đầu bài) cùng `richInlineVideoContent()` (diễn đàn, bài báo), `richInlineVideoAnchored`, khoá môi trường `richInlineVideoAnchoring`. Vì sao an toàn: chủ đề đã dàn phẳng theo khối (bước 2) ⇒ `scrollPosition` giữ đúng khối đầu màn hình (khung video đang ở đầu màn thì chính nó là mốc); ảnh có khung cố định từ cỡ khai / cỡ đầu tệp (bước 1) ⇒ ảnh phía trên không còn đổi từ 180 pt sang cỡ thật lúc ảnh về. Bài báo vốn dàn phẳng từ trước. Bộ neo còn là thứ thứ hai giành `contentOffset` với `scrollPosition` / `ForumPrependScrollKeeper`.
- `RichScrollJitterLog` giữ (đổi cao lúc đứng yên / cuộn, ảnh đổi khung sau ô chờ, vị trí nhảy) — bỏ đếm lần neo / bỏ qua và phần trừ lần bù của bộ neo.
- Giữ nguyên các vá vẫn cần: đóng băng số thời gian khi điều khiển ẩn / bài đang cuộn, thanh tua `yieldsVerticalDrag`, `trackingRichInlineVideoScroll()`, đọc bộ nhớ ngay lúc dựng hàng, `ForumPrependScrollKeeper`.
- Rủi ro: ảnh **không** có cỡ khai mà nằm giữa đầu màn hình và video đang phát (cùng màn) vẫn đổi khung một lần khi đọc được cỡ ⇒ video dưới nó dịch một lần (như trình duyệt); log `🎞️ [RichVideo]` vẫn đếm để đối chiếu.
- Chưa build (Windows), chưa thử máy.

## [1.3.1330] - 2026-12-15

### refactor: diễn đàn — dàn phẳng chủ đề thành hàng lười theo khối (đầu bài · từng khối · cuối bài)

- Anh Bửu (kế hoạch 2026-12-15 mục 8, phần A bước 2): khung ảnh / video nhảy, bài tự trôi. Gốc: cả bài là một hàng của `LazyVStack` (`ForumPostCard` → `RichContentView` = `VStack` mọi khối) ⇒ `scrollPosition` chỉ giữ đầu bài, ảnh / video trong bài đổi cỡ thì mọi thứ phía dưới trong bài trôi (lý do có vá neo video 1.3.1296); bài dài dựng / gỡ nguyên khối.
- `ForumThreadRow` (mới, `Services/Extensions/ForumNews/`): hàng đầu bài (id = đúng `PostItem.id` — đích `scrollTo` khi mở lại / nhảy trang / theo câu TTS), hàng từng khối (`<id bài>\u{1F}<i>`), hàng cuối bài (`…\u{1F}f`, chỉ khi có phản ứng / đính kèm / chữ ký); vạch ngăn (mảnh / "Trang N") gắn vào hàng đầu bài. Không dùng vị trí làm id (chèn trang trước làm lệch).
- `ForumThreadSession`: `rows` dựng lại cùng lượt mỗi khi `items` đổi (`accept`, `open`) ⇒ `prependToken` của `ForumPrependScrollKeeper` vẫn đổi cùng lượt với hàng mới. `ForumThreadSession+Rows` (mới): `parse` / tách khối chuyển sang đây (giữ file chính dưới 400 dòng), `rowAppeared` / `noteVisibleRow` đổi id hàng ⇒ id bài cho `itemAppeared` (tải trang trước / sau theo 3 bài đầu / cuối, mọi hàng của bài đều kích) và `noteVisibleItem` (trang đang đọc + tiến độ vẫn theo bài — nghĩa lưu không đổi).
- `ForumThreadContentView`: `ForEach(session.rows)`; hàng khối là `RichBlockView` với khoá TTS giữ nguyên `"<id bài>#<i>"` (tô câu, bôi đen, Nghe từ chỗ bôi đen không đổi), chạm đúp đổi gốc / bản dịch theo hàng (`originalRows`, `RichContentView.isTextBlock` thôi `private`); `.environment(\.openURL, …)` của `RichContentView` đặt lại trên nội dung. Lề giữ như thẻ cũ (đầu bài 14, khối đầu 10, giữa khối 0,7 × cỡ chữ, cuối bài 14).
- `ForumPostCard` tách thành `ForumPostHeaderRow` (vạch ngăn + avatar / tên / badge Chủ thớt / meta / "↪ trả lời") và `ForumPostFooterRow` (phản ứng, đính kèm, chữ ký — chữ ký vẫn `RichContentView` nhỏ, không khoá TTS); xoá `ForumPostCard.swift`.
- Màn bài báo đã dàn phẳng từ trước (`NewsArticleContentView`) — không đổi.
- Rủi ro: TTS theo câu vẫn cuộn tới **đầu bài** đang đọc (như cũ), chưa cuộn tới khối; vá neo video còn nguyên tới bước sau.
- Chưa build (Windows), chưa thử máy.

## [1.3.1329] - 2026-12-15

### refactor: diễn đàn & tin tức — ảnh giảm cỡ ngoài main, khung ảnh / video cỡ cố định từ cỡ khai hoặc đầu tệp ảnh

- Anh Bửu (kế hoạch 2026-12-15 mục 8, phần A): ảnh / video trong diễn đàn làm khung nhảy, bài tự trôi, ảnh tràn đè chữ; duyệt tái cấu trúc thay vì vá thêm. Đây là bước 1: tải ảnh + khung cỡ cố định.
- `RichImageLoader` (mới, `Services/RichContent/`, actor theo khuôn `ComicImageLoader` / `CoverImageLoader`): tải dạng dòng byte, đọc cỡ gốc từ thuộc tính `CGImageSource` khi mới về vài KB (trước khi giải mã), giảm cỡ bằng ImageIO ngoài main (cột 1320 px, ô lưới 600 px, ảnh cỡ chữ 160 px, trình xem ảnh bản đủ cỡ có trần điểm ảnh), `NSCache` theo dung lượng (64 MB, khoá = URL + bề ngang), gộp request trùng (huỷ một người chờ chỉ người đó nhận `CancellationError`, lượt tải dừng khi người chờ cuối rời đi), trần 4 request đồng thời, log lỗi `❌ [RichImage]` gộp theo host + lý do.
- `RichImageSizeStore` (mới): cỡ gốc ảnh theo URL (không nhả) + tỉ lệ khung video chốt một lần theo `src`.
- `RichBlock.image` / `.media` thêm `size: MediaSize?` — cỡ khai trong HTML (`width` / `height`, `data-width` / `data-height`, `style` px) đọc ở `RichContentParser.declaredSize`; Markdown không có cỡ.
- `RichMediaFrame` (mới): khung tỉ lệ cố định `Color.clear.aspectRatio + overlay` — nội dung bên trong không đổi được cỡ khung; luôn kẹp theo bề ngang cột.
- `RichRemoteImage` viết lại: chốt khung lúc dựng theo cỡ khai → cỡ gốc đã biết → ô chờ, đổi một lần khi loader đọc được cỡ đầu tệp; ảnh về vẽ `.fit` trong khung đã chốt. Giữ luật 1.3.1279 (không phóng quá cỡ thật, cạnh ≤ 120 px là icon đứng đầu dòng) — tính theo cỡ gốc.
- `RichInlineVideoView`: tỉ lệ khung chốt một lần (cỡ khai → cỡ gốc poster đã biết → 16:9, kẹp 4:5 … 2:1), poster tải về sau / bấm ▶ không đổi tỉ lệ; poster qua loader mới.
- `RichInlineParagraphView` (ảnh cỡ chữ, luật ảnh to theo cỡ gốc), `RichImageGridView` (ô lưới), `RichImageViewer` (bản đủ cỡ) chuyển sang loader mới; xoá `RichImageCache` (giải mã nguyên cỡ bằng `UIImage(data:)`, không gộp request, không trần).
- Rủi ro: ảnh không có cỡ khai mà host trả chậm vẫn đổi khung một lần (ô chờ 180 pt → cỡ thật) — nay sớm hơn (đầu tệp, không chờ cả ảnh); video khai cỡ dọc bị kẹp 4:5 như cũ. Vá neo khung video (`RichInlineVideoAnchor`) còn nguyên, gỡ ở bước sau.
- Chưa build (Windows), chưa thử máy.

## [1.3.1328] - 2026-12-15

### feat: trình duyệt — tải file về, loại app dùng được thì nhập luôn (Kệ, tiện ích, giọng vtts, sao lưu)

Yêu cầu: trình duyệt tải được file; phản hồi khung chính không hiển thị được hoặc Content-Disposition: attachment, link download ⇒ tải; có dải tiến độ huỷ được; tải xong thì nhập theo loại: truyện / truyện tranh / phim ⇒ Kệ, zip có plugin.json ⇒ cài tiện ích, .vtts ⇒ nhập giọng, .fbbackup ⇒ sao lưu, loại khác ⇒ bảng chia sẻ; toast bấm được mở chỗ vừa thêm; xoá file tạm.

- Tải: BypassBrowserTabStore+Download (mới) — decidePolicyFor navigationResponse: khung chính !canShowMIMEType hoặc attachment (trừ HTTP ≥ 400) ⇒ .download, khung con giữ mặc định WebKit; cả hai ngả didBecome download giao WKDownload cho BrowserDownloadSession và xoá mốc policyReloadURL (điều hướng thành lượt tải kết thúc bằng lỗi WebKit 102 mà clearPolicyReloadMarker bỏ qua). BypassBrowserTabStore: thuộc tính downloads, shouldPerformDownload ⇒ .download ở đầu decidePolicyFor navigationAction, deinit huỷ mọi lượt đang tải.
- Services/Browser/Download (mới): BrowserDownloadFiles — thư mục tạm tmp/BrowserDownloads/<uuid>/<tên>, lọc ký tự cấm, đoán đuôi theo MIME, cắt tên dài, xoá chỉ trong thư mục đó (isInside như LocalMediaImportWorkspace), dọn lượt bỏ dở > 30 phút khi mở trình duyệt; không phải kho lâu dài nên không khai StorageUsageCategory. BrowserDownloadSession — WKDownloadDelegate, tiến độ KVO (chỉ phát khi % nguyên / 0,1 MB đổi), huỷ, báo xong / lỗi qua PresentationEventChannel, lỗi log ❌ kèm lý do (log chỉ ghi đuôi file). BrowserDownloadRoute — phân loại theo đuôi: txt luôn là truyện, zip đọc 4 MB cuối tìm "plugin.json".
- Dải tiến độ: BrowserDownloadBanner (mới) "Đang tải <tên> · 45%" (không biết dung lượng ⇒ MB) + ✕ huỷ, "Đang nhập <tên>…" khi tải xong; đặt trên dải báo popup trong BypassWebView.
- Xếp chỗ file: BrowserDownloadHandlingModifier (+Routes, mới) — mỗi lần một file; lượt nhập chạy trong Task riêng nên đóng trình duyệt không huỷ lượt đang ghi. Kệ qua LocalFileShelfImporter, toast "Đã thêm X vào Kệ" ⇒ đóng trình duyệt, sang Kệ sách; zip tiện ích qua ExtensionZipImporter (zip không có plugin.json ⇒ về Kệ), toast ⇒ tab Tiện ích; .vtts qua VttsImportedVoiceRepository.importVoice, toast ⇒ sheet chọn giọng vtts; loại khác / file có mật khẩu / nhập lỗi ⇒ bảng chia sẻ, đóng bảng thì xoá file tạm. Bảng chia sẻ và hộp hỏi sao lưu trình bày bằng UIKit từ màn trên cùng (+Prompts, dùng LegadoPresentationPresenter.topViewController) để không vướng sheet đang mở của trình duyệt — .sheet thứ hai không hiện thì hàng chờ kẹt.
- Sao lưu: BackupCoordinator.importFromFiles chỉ thêm vào danh sách, không khôi phục ⇒ hỏi "Thêm bản sao lưu này?" (lệch câu "Khôi phục bản sao lưu này?" của yêu cầu để không nói sai), toast ⇒ màn Sao lưu & khôi phục trong sheet; .fbmanifest một mình (thiếu các phần) và lúc sao lưu đang bận ⇒ báo rồi mở bảng chia sẻ.
- Tách service để Kệ và trình duyệt đi một đường: LocalTextBookCommitter (từ ShelfView+BookImport.performImport), LocalMediaBookCommitter (từ ShelfView+MediaImport.performMediaImport), LocalFileShelfImporter (nhập một file không qua sheet, lấy lựa chọn mặc định), ExtensionZipImporter (từ RepositoryManagerView+RepoOps.importExtensionFromZip). ShelfView+BookImport / +MediaImport và RepoOps chỉ còn toast + chuyển tab, giữ nguyên chữ toast cũ.
- Điều hướng: MainTabNavigationEvents thêm .showShelfRoot / .showExtensionsRoot; MainTabView chỉ đưa tab về trang gốc khi không có màn nào phủ tab (Reader mở trình duyệt thì giữ Reader), Kệ dùng lại lệnh sourceChangedNavigateToShelf để về mục Kệ sách.
- Rủi ro: PDF / TXT / MP4 trình duyệt hiển thị được thì chỉ tải khi máy chủ gửi attachment hoặc link có download; link tải mở bằng target=_blank để lại tab trống; chạm toast giọng / sao lưu lúc trình duyệt đang mở sheet khác thì sheet chọn giọng / Sao lưu không hiện; trình duyệt đóng trước khi chạm toast giọng / sao lưu ⇒ chỉ sang tab Cài đặt; toast Kệ / Tiện ích chờ 0,45 s cho trình duyệt đóng xong mới đổi tab (chưa đo trên máy).
- Chưa build (Windows), chưa thử máy.

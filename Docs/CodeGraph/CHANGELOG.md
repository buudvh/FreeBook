# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1323] - 2026-12-15

### feat: màn lỗi của nguồn gợi ý bật DNS mã hoá cho nguồn rồi thử lại khi không tìm thấy máy chủ

- Anh Bửu yêu cầu (kế hoạch 2026-12-15, ý 11): ở khối lỗi có "Thử lại" + "Mở link lỗi" (tải danh sách, trang chi tiết, chương), lỗi là không tìm thấy máy chủ (-1003) / tra DNS lỗi (-1006) — kể cả lỗi đi qua `fetch` của JS — thì có nút "Bật DNS mã hoá cho nguồn này rồi thử lại": bật cờ riêng của nguồn rồi thử lại; nguồn đã bật cờ thì ẩn.
- Trả lời câu hỏi "cờ riêng có phụ thuộc công tắc chung không" (đọc `EncryptedDNSRepository`): **không**. `isNeeded` = công tắc chung **hoặc** có nguồn bật cờ; `sourcesDidChange()` làm mới không phải lúc mở app nên định tuyến máy chủ ngay (`route(resolver)`) và bật proxy nội bộ 127.0.0.1; `fetch` của JS chạy ngoài main chờ proxy sẵn cổng. Ngoại lệ: lần dò máy chủ trước lỗi (đang lùi về DNS thường, `activeResolver == nil`) thì cờ chưa có tác dụng tới khi dò lại thành công.
- Mã lỗi đi qua JS: `JSFetchTrace` ghi thêm mã `NSURLErrorDomain` của fetch lỗi (`JSExecutor.tracingFetch(_:requestURL:error:)`, truyền `fetchError` ở `_nativeSyncFetch`); `ExtensionLoadError.failedFetchErrorCode` mang mã đó ra ngoài (script tự bắt fetch lỗi rồi ném lỗi riêng vẫn nhận ra).
- `SourceErrorLink.isHostLookupFailure` (đặt trong `resolve(from:…)`): xét mã fetch của lớp bọc, rồi chuỗi `NSUnderlyingErrorKey` của lỗi gốc (tối đa 6 tầng) — mọi màn đã dựng link bằng `resolve` tự có cờ.
- `EncryptedDNSRetryButton` (mới, `Views/Common/ErrorLink/`): chỉ hiện khi lỗi tra tên miền + biết nguồn + nguồn còn cài + chưa bật cờ + công tắc chung tắt; bấm ⇒ `ExtensionEncryptedDNSToggle.save` (đổi từ `private` thành helper dùng chung, trả `Bool`) ⇒ toast "Đã bật DNS mã hoá cho … — đang thử lại…" ⇒ đúng hành động "Thử lại" của màn. Kiểu `.bordered`, nền tối dùng `.capsule`.
- Gắn ở: lỗi tải chương Reader (`ReaderView+Controls`), truyện tranh (`ComicReaderView`), Chi tiết truyện (`BookDetailView.errorView`), Mục lục (`BookDetailTOCErrorBlock`, thêm `packageId` qua `BookDetailTOCView`), danh mục Khám phá (`DiscoveryCatalogErrorView`), tab Trang chủ dạng section (`ExploreSectionsView`), tab thể loại (`DiscoveryCategoryTabView`), danh sách Thể loại / Xem thêm (`CategoryNovelsListView`), và trang "Nguồn lỗi" của tìm mọi nguồn (`SearchFailedSourcesView`).
- Chưa phủ: nguồn Legado (`LegadoEngineSession+Fetch.engineError` đổi URLError thành `LegadoEngineError.network(url:message:)`, bỏ mã lỗi — đổi case này đụng 9 chỗ so khớp nên để sau), chân tải thêm `LoadMoreFooter`, khối lỗi trình phát phim / âm thanh (khung chật).
- Chưa build (Windows), chưa thử máy (cần một nguồn bị nhà mạng chặn DNS để thấy nút).

## [1.3.1322] - 2026-12-15

### feat: Tìm kiếm — tìm tất cả nguồn báo nguồn lỗi, xem lý do và thử lại từng nguồn

- Anh Bửu yêu cầu (kế hoạch 2026-12-15, ý 10): tìm trên tất cả nguồn phải phân biệt nguồn lỗi với nguồn không có kết quả; cuối danh sách có hàng "N nguồn lỗi ›" mở danh sách lý do từng nguồn, "Mở link lỗi" và "Thử lại" riêng; nguồn lỗi không chèn vào giữa danh sách để danh sách không nhảy.
- `LegadoSearchScheduler`: thay `[ExtensionItemResult]?` bằng `Outcome` (`.found` / `.failed(Error)` / `.skipped`) — trước đây mọi lỗi bị nuốt thành `nil` như "không có kết quả". Nguồn bị bỏ qua vì `shouldStart` (vừa tắt NSFW) và lượt bị huỷ là `.skipped`, không phải lỗi. Thêm `searchOne(_:query:)` dùng chung cho lượt tìm và nút "Thử lại". Đường tiện ích JS vốn ném lỗi (`ExtensionManager.searchPage` bọc `ExtensionLoadError` mang URL `fetch` lỗi) nên giờ đi thẳng tới màn hình.
- `SearchView`: `SourceSearchState.failed(reason:link:)` (link qua `SourceErrorLink.resolve`, dự phòng `sourceUrl` của nguồn); nguồn lỗi vẽ `EmptyView` trong danh sách, hàng "N nguồn lỗi ›" ở cuối `LazyVStack` và dưới câu "Không tìm thấy truyện nào trên các nguồn"; thêm một `@State failedSources` (từ khoá + số lượt + cờ mở trang) và `navigationDestination`.
- `SearchView+FailedSources` (mới): đổi `Outcome` → trạng thái, hàng "N nguồn lỗi ›", "Thử lại" một nguồn (tìm lại trang 1 với từ khoá của lượt đang hiện, bản ghi tiện ích mới nhất; kết quả về muộn của lượt cũ bị bỏ theo số lượt).
- `SearchFailedSourcesView` (mới, trang đẩy vào "Nguồn lỗi"): mỗi nguồn một hàng — tên, lý do (đỏ, giữ chỗ 2 dòng), "Thử lại", "Mở link lỗi" (`.errorLinkBrowser` riêng của trang, nhớ nguồn của hàng đang mở ⇒ đóng trình duyệt chép cookie rồi thử lại đúng nguồn đó). Hàng đổi trạng thái tại chỗ (đang thử lại / tìm thấy N kết quả / không có kết quả / lỗi lại), không biến mất khi thử lại thành công; nguồn lỗi về muộn nối cuối.
- Rủi ro: nguồn lỗi lặp lại nhiều (hàng trăm nguồn Legado chết) làm hàng đếm lớn nhưng không còn lẫn vào kết quả; lý do là `localizedDescription` của lỗi (có thể dài / tiếng Anh, cắt 2 dòng).
- Chưa build (Windows), chưa thử máy.

## [1.3.1321] - 2026-12-15

### feat: Kệ sách — kéo thả tự xếp nhóm truyện đã ghim, app nhớ thứ tự

- Anh Bửu yêu cầu (kế hoạch 2026-12-15, ý 12): nhóm "Đang ghim" trên Kệ tự xếp được bằng kéo thả, app nhớ thứ tự; nhóm chưa ghim giữ thứ tự đọc gần nhất; lối vào chép khuôn "Sắp xếp lại" của Bộ sưu tập, áp cho mọi kiểu hiển thị Kệ.
- `PinnedBookOrderStore` (mới, `Services/Books/`): thứ tự là mảng `bookId` trong `UserDefaults` khoá `shelfPinnedOrder` (không đổi `@Model`; khoá chữ thường không dấu chấm ⇒ Sao lưu tự gói). Khuôn `NsfwBookMarkStore`: `@Observable` + `revision`, mảng sau `NSLock`, ghi trên main. Xếp ổn định theo cặp (hạng, vị trí cũ).
- Luật: ghim mới ⇒ lên đầu nhóm (`BookTransactionCoordinator.setPinned`, chỉ khi trước đó chưa ghim — khôi phục sao lưu gọi lại không xáo thứ tự); bỏ ghim / rời kệ (`setOnShelf`, `removeFromShelf`, upsert `addBookToShelf` khi rời kệ, `removeFromShelf(bookIds:)` theo lô) / xoá truyện (`BookStorageManager+SideData.deleteBookSideData`) ⇒ bỏ khỏi danh sách; truyện ghim chưa có trong danh sách (ghim từ bản cũ, khôi phục sao lưu) đứng sau, theo thứ tự đọc gần nhất.
- Đổi nguồn: `BookSourceMigrator.copyBookScopedSettings` chép chỗ (truyện mới chen ngay sau truyện cũ), `removeBookScopedSettings` bỏ id.
- `ShelfBookPartition`: nhóm ghim xếp theo store (đọc `orderedIds` trong `body` ⇒ kéo xong Kệ vẽ lại ngay). `ShelfKindFilter` giữ thứ tự khi lọc.
- Lối vào: nút chữ "Sắp xếp lại" cuối tiêu đề nhóm "Đang ghim" (`ShelfSectionHeaderView.onReorder`, `ShelfBooksLayoutView.Header.onReorder`, nối ở `ShelfView+Layout.shelfGroups`) khi có từ 2 truyện ghim và không ở chế độ chọn nhiều — tiêu đề nhóm dùng chung cho danh sách lẫn lưới / chỉ bìa.
- `PinnedBooksReorderSheet` (mới): chép `CollectionsReorderSheet` (`List` + `.onMove`, luôn chế độ sửa, `.pageTitle("Sắp xếp lại")`, nền kính ở chỗ trình bày), hàng = bìa nhỏ + tên đã dịch. Đang lọc loại / NSFW chỉ xếp truyện đang hiện; truyện ghim đang ẩn giữ nguyên chỗ (`applyVisibleOrder`). `ShelfView` chỉ thêm một `@State` + một dòng `.pinnedBooksReorderSheet`.
- Rủi ro: đổi nguồn **không** mang `isPinned` sang truyện mới (`BookSourceChangeCoordinator` không đặt) ⇒ thứ tự chép sang chưa có tác dụng thấy được cho tới khi ghim lại; khôi phục sao lưu ghi thẳng `UserDefaults` ⇒ thứ tự khôi phục có hiệu lực sau khi mở lại app; Bộ sưu tập vẫn xếp nhóm ghim theo thứ tự đọc.
- Chưa build (Windows), chưa thử máy.

## [1.3.1320] - 2026-12-15

### perf: Name từ tiện ích — tra từ điển một lượt cho mọi gói, log đo thời gian từng bước

- Anh Bửu: "lấy name bằng ext bị chậm rất bất thường, tìm nguyên nhân chậm, tìm cách fix" — duyệt qua /restate: chậm ở bước bấm lấy name → hiện danh sách bộ, tiện ích STV.
- Đã đo và loại: tải thử một truyện STV công khai từ máy Windows — trang truyện 66 KB, `namesys.php` 82 KB / 13 khối / không có `<br>`, mỗi lần ~0,1 s. Cỡ này thì SwiftSoup dựng HTML + lọc quảng cáo, `div.html()`, base64 thân `fetch` chỉ tốn vài chục ms ⇒ không sửa `JSExecutor` / `JSDom` / `fetch` dùng chung. ATS cho http đã mở (`NSAllowsArbitraryLoads`).
- **Gốc chậm chưa xác định được từ code.** Dữ liệu nhỏ như vậy thì chỉ có *chờ* mới chậm bất thường: `fetch` lỗi / hết giờ (15 s) ⇒ browser ẩn chờ thêm tới 15 s mà script vẫn nhận 200; đồng bộ cookie WebKit lần đầu mỗi host (nhảy main, tới 2 s); pool concurrency bận (JS chạy đồng bộ, chặn thread). Cần log trên máy để chốt.
- Log `⏱️ [NameSource]` (chỉ có khi bật "Ghi log hệ thống"): trễ từ lúc bấm tới lúc `name.js` chạy; đồng bộ cookie; từng `fetch` (host + path, status, KB, ms, có qua browser ẩn không); dòng tổng của `name.js` (dựng executor · nạp script · chạy = cookie + fetch + phần còn lại là dựng HTML + chạy JS · đọc kết quả); dựng bộ (đọc từ điển riêng · tách + lọc dòng · tra từ điển); tổng tới danh sách bộ. Đo qua `JSExecutor.fetchTiming` (`JSFetchTimingRecorder`, file mới `JSExecutor+FetchTiming.swift`) — executor khác để `nil`, không ghi gì thêm. Dòng `❌ name.js lỗi` ghi thêm thời gian đã chạy. `namePacks` gọi `prepareScript` + `callAsync` riêng (đúng như `runAsync`) để đo từng bước.
- Bớt lãng phí ở bước dựng bộ (chắc chắn có, nhưng chỉ cỡ mili giây tới dưới một giây với truyện lớn — không phải gốc "bất thường"): `AIBookDataInspector.NameLookupContext` — Name / VP riêng của truyện đọc một lần, từ điển chung chụp một lần (trước đó mỗi name ~6 lần khoá + chép bản chụp), từ điển gốc chưa nạp thì đọc `.dat` một lần cho cả lượt (trước đó `existsInBaseDictionary` hỏi file — có file thì nạp lại cả `.dat` — cho từng name). `NameSourceSession.buildRun` dùng một bộ cho mọi gói (trước đó mỗi gói đọc lại hai file riêng truyện). `decorateExtractedNames(names:bookId:)` cho kết quả y như cũ ở Lọc name local và AI.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy — anh bật "Ghi log hệ thống", lấy name lại một lần rồi gửi các dòng `⏱️ [NameSource]` (kèm `🐢 [MainHang]` nếu có).

## [1.3.1319] - 2026-12-15

### feat: Cài đặt TTS thêm công tắc "Giọng riêng cho truyện này" — trình đọc, giọng, tốc độ theo từng truyện

- Anh Bửu yêu cầu (plan 2026-12-15 mục 16, chọn công tắc theo từng truyện): đang nghe một truyện thì Cài đặt TTS có công tắc "Giọng riêng cho truyện này"; bật ⇒ lưu trình đọc + giọng + tốc độ hiện tại cho truyện, mọi lần đổi khi đang nghe truyện đó chỉ vào bản riêng, không đè cài đặt chung; nghe truyện đó tự áp, sang truyện chưa bật về cài đặt chung; tắt ⇒ xoá bản riêng.
- `TTSBookVoiceStore` (mới, `Services/TTS/BookVoice/`): bản riêng theo `bookId` ở khoá `ttsBookVoiceProfiles` (VieNeu lưu giọng kèm model `nano:` / `turbo:`). Cách áp: sao khoá chung ra bản dự phòng rồi ghi giá trị của truyện vào khoá chung (nhiều chỗ đọc thẳng `ttsTool` / khoá giọng); rời truyện ⇒ chép giá trị đang dùng vào bản riêng (bắt cả chỗ ghi khoá không qua `TTSManager`) rồi trả khoá chung. Bất biến: có bản dự phòng ⇔ có dấu đang áp; áp lại cùng truyện không sao lần hai. Sao lười theo trình đọc (đổi trình đọc lúc đang áp mới sao thêm khoá của nó) ⇒ đổi giọng NghiTTS / VieNeu ở màn Giọng dự phòng không bị trả lại.
- `TTSManager+BookVoice.swift` (mới): công tắc bật / tắt, áp ở `startSpeaking` (sau `stopCurrentPlayback`, trước khi đọc `chunkLength`), trả cài đặt chung 1,5 s sau khi dừng hẳn nếu chưa nghe lại (nút tai nghe Reader dừng rồi đọc lại cùng truyện không phải đổi trình đọc hai lần), dời dấu khi đổi nguồn lúc đang nghe (`handOffSession`), sao khoá trình đọc mới ở `noteReaderToolChanged`. Nạp lại vào bộ nhớ như đổi ở menu "Trình đọc" (đường dẫn / cấu hình TTS tiện ích như `TTSSettingsView`). TTS tiện ích trong bản riêng đã gỡ ⇒ dùng cài đặt chung + log `❌`.
- `TTSManager.swift`: `init` gọi `recoverStaleOverride()` trước `GoogleTTSRetirement` (app chết lúc đang áp ⇒ trả khoá chung); `loadParamsForCurrentTool` bỏ `private`; mốc "tiếng đầu" của `nghiEnergyTelemetry` dời xuống sau lúc áp (đúng trình đọc).
- `TTSBookVoiceToggleRow` (mới) ở thẻ đầu Cài đặt TTS dưới "Trình đọc", chỉ hiện khi có phiên nghe; dòng phụ một dòng đổi chữ tại chỗ. Tắt ⇒ trình đọc / giọng / tốc độ về chung ngay, đóng Cài đặt ⇒ dựng lại đoạn như mọi lần đổi trình đọc.
- Theo `bookId`: `BookSourceMigrator.copyBookScopedSettings` (truyện đích đã có bản riêng thì giữ) / `removeBookScopedSettings`, `BookStorageManager.deleteBookSideData`.
- `BackupSettingsArchiver`: ba khoá trạng thái áp không sao lưu; sao lưu lúc đang áp thì khoá chung lấy từ bản dự phòng (không lưu nhầm giọng của truyện làm cài đặt chung); khôi phục thì rời truyện trước.
- Rủi ro: áp / trả đổi `tool` ⇒ chạy đúng đường đổi trình đọc (xoá đệm, nạp sẵn engine, nhả runtime vtts khi rời vtts) — bấm nghe truyện có bản riêng khác trình đọc chung chậm hơn một nhịp; khôi phục sao lưu lúc đang nghe truyện có bản riêng thì bộ nhớ giữ giá trị của truyện tới lần mở app sau.
- Chưa build (Windows), chưa thử máy.

## [1.3.1318] - 2026-12-15

### feat: hẹn giờ TTS thêm "Hết N chương" và nhỏ dần trước khi dừng (cả phim / nhạc)

- Anh Bửu yêu cầu (plan 2026-12-15 mục 3): hẹn giờ tắt TTS thêm "Hết 2 / 3 / 5 / 10 chương" (chương đang nghe dở là chương thứ nhất); sắp hết hẹn giờ thì âm lượng hạ dần rồi mới dừng, dừng xong trả âm lượng như cũ; áp cho mọi trình đọc và cho hẹn giờ phim / nhạc.
- `TTSManager.SleepTimerMode` thêm `chapters(total:remaining:)`; `remaining` tính cả chương đang nghe, mỗi chương hết hẳn (`nextParagraph` / `skipForward` ở chunk cuối) giảm 1, hết chương lúc còn 1 ⇒ tạm dừng và về lại N. Nhảy chương tay và chương bỏ qua vì lỗi không đếm. Lưu N ở khoá `ttsSleepTimerChapters` (mở lại app là vòng mới).
- Code hẹn giờ chuyển khỏi `TTSManager.swift` (3364 → 3288 dòng) sang `TTSManager+SleepTimer.swift` (chọn mốc, lưu / nạp, đếm chương, hết giờ) và `TTSManager+SleepFade.swift` (nhỏ dần); trạng thái phụ ở `SleepTimer/TTSSleepTimerState.swift`.
- Nhỏ dần TTS: hẹn theo phút = 20 giây cuối; hẹn theo chương = đoạn (dòng cha) cuối của chương cuối, tối đa 20 s, thời lượng còn lại đọc từ trình phát + tiếng đã tổng hợp của chunk sau + ước theo số chữ. Hệ số (giây còn lại / vùng)², chỉ giảm trong một lượt. Áp bằng `AVAudioPlayer.volume` cho hàng đợi offline (`NghiAudioPlayerQueue.setFadeVolume`, player tạo mới nhận mức hiện tại) và trình phát online; Siri đặt `AVSpeechUtterance.volume` theo từng câu (`SiriTTSService.utteranceVolume`); hết giờ lúc câu Siri đang nhỏ thì bỏ câu đó (phát tiếp đọc lại đoạn ở âm lượng thường, không thì thì thầm hết câu). Hết giờ, dừng cuối chương, đổi / huỷ hẹn giờ, dừng hẳn ⇒ trả 1.
- Sửa kèm: "Hết chương" trước đây phát tiếp sau khi tự dừng là đọc lại chunk cuối rồi dừng tiếp ngay; nay nhớ dấu dừng theo phiên + chương ⇒ phát tiếp là sang chương kế, không nhỏ dần lại.
- Popup Hẹn giờ TTS (`TTSSleepTimerPopup`) thêm khối "Hết nhiều chương" (lưới 4 ô + chú thích "Tính cả chương đang nghe là chương thứ nhất") qua tham số tuỳ chọn mới của `SleepTimerOptionsView`; header "Dừng sau N chương · còn R"; badge "R chương". Sheet hẹn giờ phim / nhạc không đổi giao diện.
- `MediaSleepTimer` (phim / nhạc): 20 giây cuối của mốc phút báo hệ số qua `onFadeVolume`, nhịp 0,25 s trong vùng này (không đổi mốc hết giờ); hết giờ tạm dừng rồi trả 1, đổi / huỷ / reset cũng trả 1. `VideoPlaybackSession+SleepTimer` / `AudioPlaybackSession+SleepTimer` gán `player.volume`. Trang nhúng không đếm nên không nhỏ dần.
- Rủi ro: ước thời lượng đoạn cuối sai thì còn chút tiếng lúc dừng hoặc im vài giây trước khi dừng; `player.volume` của phim / nhạc trước đây không ai đặt — nếu sau này có chỗ chỉnh âm lượng riêng thì phải nhân với hệ số này.
- Chưa build (Windows), chưa thử máy.

## [1.3.1317] - 2026-12-15

### feat: màn xem phim + màn nghe — chip "Tiếp tục từ 12:34 · Xem từ đầu" khi mở lại

- Anh Bửu duyệt mục 7 của plan cải tiến 15/12, chỉ phần chip: mở lại phim mà app tự tua tới chỗ cũ thì hiện "Tiếp tục từ 12:34 · Xem từ đầu". Không làm phần nhớ tốc độ theo tiện ích (anh không chọn) — tốc độ vẫn về 1× mỗi phim như cũ.
- Màn xem phim: lượt mở phim tự tua tới giây đã lưu (`VideoPlaybackSession+Playback.handleItemStatusChange`, giây > 5 — kể cả mở lại lúc khởi động đang dừng sẵn) ⇒ chip góc dưới trái khung phim, tự ẩn sau 5 giây; bấm "Xem từ đầu" ⇒ tua về 0 (đang dừng thì vẫn dừng). Công tắc "Tự bỏ qua mở đầu / kết thúc" đang bật thì đoạn mở đầu sát giây 0 lại được tự bỏ như lần xem đầu, kèm "Xem lại".
- Màn nghe: kiểm code thấy cũng tự tua tới giây nghe dở khi mở album / bài (`AudioPlaybackSession+Loading.startPoint` → `+Player`, giây > 2) ⇒ làm y vậy: chip dưới dải báo ở đầu vùng trang (`AudioSeekChipBanner` trong `AudioPlayerScreen`), "Xem từ đầu" ⇒ tua về 0. Chỉ màn nghe vẽ chip, ngoài màn nghe không thành toast (khác `AudioPlaybackNotice`).
- Chỉ lượt **mở** mới hiện chip: `MediaSeekChipState.armResume` ghi `loadGeneration` ngay sau lượt nạp đầu của lần mở (`VideoPlaybackSession+Loading.start`, `AudioPlaybackSession+Loading.beginPlayback`), `resumeDidApply` so generation lúc tua ⇒ đổi server, thử lại, bản tải ↔ trực tuyến, dự phòng mất tiếng (cũng tua tới giây đang xem) không hiện chip. Mở lại phim đang phát (không tự tua) cũng không hiện.
- Dùng lại chip của việc "Tự bỏ qua mở đầu / kết thúc" (commit trước): thêm loại `MediaSeekChip.Kind.resumed(seconds:)`. Phiên nghe giữ chip ở thuộc tính tĩnh `AudioPlaybackSession.seekChip` (`AudioPlaybackSession+SeekChip`, vì `AudioPlaybackSession.swift` đã 397 dòng; phiên là singleton nên vẫn một bản), xoá ở `detachCurrentItem` (lượt nạp mới, `stopSession`).
- Giờ hiện theo định dạng của từng màn: phim `12:34` / `1:02:03` (`VideoTimelineRow.format`), nhạc `03:25` (`AudioPlayerFormat.time`). Log `⏪ [VideoPlayer|AudioPlayer] Chip «Xem từ đầu»`.
- Phụ thuộc commit "tự bỏ qua mở đầu / kết thúc" (dùng chung `MediaSeekChip`, `MediaSeekChipState`, `MediaSeekChipView`).
- Rủi ro: tự bỏ qua mở đầu và chip "Tiếp tục từ" cùng lúc (giây đã lưu rơi đúng đầu đoạn mở đầu) ⇒ chip mới nhất thắng.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1316] - 2026-12-15

### feat: trình phát phim — tự bỏ qua mở đầu / kết thúc theo tiện ích

- Anh Bửu duyệt mục 6 của plan cải tiến 15/12: "Tự bỏ qua mở đầu / kết thúc" — công tắc theo tiện ích, tới đoạn mở đầu thì tự tua và hiện "Đã bỏ qua mở đầu · Xem lại".
- Công tắc "Tự bỏ qua mở đầu / kết thúc" ở ngăn kéo ⋯ của màn xem phim, ngay sau "Tự sang phim đề xuất" (`VideoAutoSkipDrawerRow`); nhớ theo tiện ích (`VideoAutoSkipPreferenceStore`, khoá `videoAutoSkipSegmentsByPackage`, khuôn `VideoHardSubtitlePreferenceStore`), mặc định tắt; ẩn khi đang nhúng trang.
- Dùng `timeSkips` sẵn có của track (bản phim đã tải lấy từ manifest). Hợp đồng tiện ích chỉ có `{fromTime, toTime}`, không nói đoạn là mở đầu hay kết thúc ⇒ suy theo vị trí trong tập (`VideoSkipSegmentKind`): đoạn kết thúc trước mốc 1/3 tập = mở đầu; đoạn bắt đầu từ mốc 2/3 tập = kết thúc; chưa biết độ dài tập hoặc đoạn nằm giữa tập = không rõ ⇒ không tự bỏ, giữ nút "Bỏ qua" như cũ. Ngưỡng là giá trị khởi điểm.
- Tick 0,5 giây (`VideoPlaybackSession+AutoSkip.autoSkipIfNeeded`, gọi trước `updateSkipTarget` ở `+Playback.handleTick`) chỉ tự bỏ khi phim native đang phát, đầu phát vừa đi vào đoạn (cách đầu đoạn ≤ 3 giây — tự kéo vào giữa đoạn thì để yên), công tắc của tiện ích đang bật, và đoạn chưa xử lý trong tập này.
- Mở đầu ⇒ tua tới cuối đoạn + chip "Đã bỏ qua mở đầu · Xem lại" góc dưới trái khung phim (nút "Bỏ qua" vẫn ở góc dưới phải); chip tự ẩn sau 5 giây. Bấm "Xem lại" ⇒ tua về đầu đoạn, đoạn đó không tự bỏ lại trong tập này (nút "Bỏ qua" hiện như thường).
- Kết thúc ⇒ hết tập app sẽ tự sang tập kế / mục kế của playlist (`canPlayNext`, không hẹn giờ "Hết tập") thì sang luôn bằng đúng nhánh hết tập `advanceAfterEpisodeEnded`, tập mới phát thì báo "Đã bỏ qua kết thúc tập trước"; không thì tua tới cuối đoạn + chip "Đã bỏ qua kết thúc · Xem lại" (đoạn sát cuối tập ⇒ hết tập tự nhiên, chuỗi hẹn giờ / tự sang phim đề xuất chạy như cũ). App không có công tắc "tự sang tập" riêng — tập kế luôn tự phát khi hết tập, trừ hẹn giờ "Hết tập".
- "Một lần mỗi tập": `VideoAutoSkipMemory` nhớ đoạn đã xử lý theo lượt mở phim + chỉ số tập ⇒ đổi tập / đóng rồi mở lại thì làm mới; nạp lại cùng tập (đổi server, thử lại, bản tải ↔ trực tuyến, dự phòng mất tiếng) vẫn giữ.
- Chip dùng chung cho mục 7 (chip "Tiếp tục từ … · Xem từ đầu"): model `MediaSeekChip` + trạng thái `MediaSeekChipState` (`Services/Media/`, khuôn `playbackNotice`: chip mới thay chip cũ, xoá ở mỗi lượt nạp và `stop()` qua `resetPlaybackSource`), view `MediaSeekChipView` (`Views/Common/`). Cửa sổ phim nhỏ hiện chữ của chip (không nút) khi không có dòng báo khác (`VideoMiniPlayerNotice`).
- Log `⏭️ [VideoPlayer] Tự bỏ qua mở đầu / kết thúc (từ–đến / độ dài)`, `⏪ [VideoPlayer] Chip «Xem lại»`.
- Rủi ro: đoạn mở đầu của tiện ích dài quá 1/3 tập (phim rất ngắn) hoặc kết thúc bắt đầu trước 2/3 tập sẽ bị coi là không rõ; sang tập kế ngay ở đoạn kết thúc nghĩa là bỏ luôn phần sau đoạn đó (đoạn xem trước tập sau).
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1315] - 2026-12-15

### feat: Name từ tiện ích — nút "Tìm" cạnh ô tên truyện

- Anh Bửu: "thêm giúp tôi 1 nút tìm kiếm bên ô nhập tên truyện của name tiện ích" — duyệt qua /restate.
- `NameSourceSearchView.queryField`: thêm nút "Tìm" bên phải ô "Tên truyện", cùng khuôn nút "Lấy name" của ô link (rộng 72, chữ nửa đậm, đệm phải 4). Chạm ⇒ ẩn bàn phím rồi `session.search()`; ô trống ⇒ nút mờ; đang tìm trang đầu (`searchState == .loading`, chưa có kết quả) ⇒ vòng xoay đứng đúng chỗ nút. Phím Tìm trên bàn phím chạy như cũ; tiện ích không có tìm kiếm thì cả hàng vẫn mờ như trước.
- Chưa build được (Windows). Chưa thử trên máy.

## [1.3.1314] - 2026-12-15

### fix: màn khoá / Trung tâm điều khiển khi nghe truyện bỏ chữ "(Đoạn x/x)"

- Anh Bửu: "bỏ chữ (đoạn x/x) của phần nghe ở màn hình khóa và trung tâm điều khiển".
- `TTSManager.publishNowPlayingInfo`: dòng dưới tên truyện (`MPMediaItemPropertyArtist`) chỉ còn tên chương đã dịch ("Chương 12: …"), trước là "Tên chương (Đoạn 5/42)". Tên chương rỗng vẫn là "Chương hiện tại" như cũ (đặt lúc chuẩn bị metadata). Chỉ TTS ghi chữ này; nhạc và phim không đổi.
- Thanh tiến độ ở màn khoá giữ nguyên (thời lượng vẫn đếm theo số đoạn của chương).
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1313] - 2026-12-15

### fix: tên truyện / phim / nhạc còn sót viết hoa chữ đầu mỗi từ — layout Khám phá, màn nghe, màn xem phim, TTS

- Anh Bửu: "tôi thấy tên truyện/phim/nhạc trong layout không theo titlecase, fix lại cho đúng, xem còn chỗ nào không?" — duyệt qua /restate, chọn viết hoa cả tên bài hát. Kệ, Tìm kiếm, Khám phá kiểu danh sách / lưới, Chi tiết, Reader vốn đã viết hoa; các chỗ dưới còn để nguyên văn nguồn trả về ("đấu phá thương khung" ⇒ "Đấu Phá Thương Khung").
- Layout trang chủ Khám phá (section theo `layout` của tiện ích): tên item ở thẻ lưới / hàng ngang (`ExploreItemCard`, trừ thẻ tròn — thường là nghệ sĩ / danh mục), hàng danh sách + bảng xếp hạng (`ExploreListRow`), banner (`ExploreBannerView`) đi `ExploreRenderContext.displayTitle` = `display` (phồn → giản, dịch) rồi `DisplayTextFormatter.titleCase`. Mô tả, nhãn bìa, tiêu đề section, chip danh mục, chủ đề diễn đàn / bài báo giữ nguyên.
- Màn nghe: tên album (`displayAlbumTitle`) và tên bài (`Track.displayTitle`) viết hoa ở thuộc tính hiển thị của phiên ⇒ header, trang đĩa, trang lời, danh sách bài, sheet điều khiển nhanh, ngăn kéo "…", đĩa nghe, màn khoá cùng đổi. Gợi ý bài (`AudioSuggestionRow`) và mục playlist nhạc (`PlaylistItem.displayTitle(kind: .audio)`) cũng vậy.
- Màn xem phim: `displayBookTitle` ⇒ thanh trên, phần chi tiết, dòng Video của hub, màn khoá. Playlist video: dòng phụ tên phim qua `PlaylistItem.displaySubtitle(kind:)` (nghệ sĩ của nhạc giữ nguyên). Tên tập giữ nguyên văn.
- TTS: tên truyện ở đĩa nghe / sheet nghe / mục lục sheet nghe (`TTSManager.displayedBookTitle`) và ở màn khoá / Trung tâm điều khiển (tên chuẩn bị cho `NowPlayingStaticMetadata`). Hub › Tác vụ AI: tên truyện của từng tác vụ.
- Không đổi luật của `titleCase` (từ ≤ 3 chữ viết hoa như "MV", "AI" giữ nguyên; từ dài hơn thành hoa đầu) và không đổi dữ liệu lưu (`Book`, playlist vẫn ghi tên gốc). Ghi luật vào `ui-conventions.md`.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1312] - 2026-12-15

### feat: sao lưu — gửi Telegram xong thì xoá bản vừa tạo, sao lưu tự động chỉ giữ 1 bản trong máy

- Anh Bửu: "sau khi sao lưu thành công lên google drive hoặc telegram hãy xóa bản sau lưu vừa tạo trên máy", "tự động sao lưu google drive tôi thấy chưa tự dọn file backup trên máy", "chỉ giữ 1 bản ở máy thôi" — duyệt bảng 12 trường hợp qua /restate, chọn chỉ đếm bản tự động.
- Nút "Tạo và gửi qua Telegram" (`createAndSendToTelegram`): Telegram nhận xong ⇒ xoá file vừa tạo khỏi máy qua `removeLocalCopyAfterUpload` (toast "… và xoá bản trong máy"; xoá hỏng ⇒ "(chưa xoá được bản trong máy)"). Gửi lỗi ⇒ giữ file. Hai nút "Tải lên Drive" / "Gửi Telegram" trong danh sách bản trong máy đã xoá sẵn từ trước — không đổi.
- Sao lưu tự động (theo lịch và "Chạy ngay"): máy chỉ giữ **1** bản `freebook-auto-*` mới nhất — bản vừa tạo, gửi được hay lỗi đều giữ (lỗi thì còn bản để gửi tay lại). Hằng mới `DriveAutoBackupPolicy.maxLocalVersions = 1`, tách khỏi `maxVersions = 5` (Drive vẫn giữ 5). Trước đó máy giữ tới 5 bản ⇒ anh thấy "chưa tự dọn".
- Kỳ theo lịch mà dữ liệu không đổi (cổng "không có gì đổi") giờ cũng dọn bản tự động trong máy về 1 — máy đang có 5 bản cũ thì không phải chờ tới lần dữ liệu đổi. Cổng giữ nguyên luật cũ (cần archive của lượt thành công gần nhất còn trong máy): giữ 1 bản chứ không xoá hết là vì vậy.
- Bản anh tự tạo, tự đổi tên, nhập từ Files không bao giờ bị lượt tự động xoá (chỉ file tên `freebook-auto-*`). Bản tự động tải về từ Drive vẫn mang tên đó nên vẫn bị tính và dọn khi quá 1 bản.
- Giải thích của mục "Đích sao lưu" (`DriveAutoBackupSettingsView`) thêm câu "trong máy chỉ giữ 1 bản tự động mới nhất".
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1311] - 2026-12-14

### feat: Kệ sách — lọc loại bằng nút trên header, chủ đề và bài báo vẽ như Khám phá

- Anh Bửu: "Đổi chip tất cả/truyện chữ/truyện tranh/... ở kệ sách thu vào nút lọc", "Kiểu hiển thị của tin tức và diễn đàn ở kệ sách làm cho giống ở khám phá" — duyệt bản Đề xuất của mockup https://claude.ai/artifact/UnujFWxQJqWoxesaPnLM2J.
- Bỏ hàng chip loại (`ExtensionKindFilterBar`) ở đầu trang Kệ sách và Lịch sử. Thay bằng nút lọc `ShelfKindFilterMenuButton` trên header, giữa 🔍 và "…" (cùng cụm, khung `pairIconWidth`, icon `line.3.horizontal.decrease.circle`, tô đặc khi đang lọc). Chỉ hiện ở hai tab đó và khi kệ ∪ lịch sử có từ 2 loại trở lên (như thanh chip cũ). Hàng chip vẫn dùng ở Tìm kiếm.
- Chạm nút ⇒ menu chọn một: "Tất cả" + chỉ các loại đang có trên kệ ∪ lịch sử (trước là đủ 6 chip), mỗi dòng có dòng phụ số mục của trang đang xem ("4 truyện", "2 chủ đề", "1 bài báo", "Tất cả" = "N mục" — sau lọc NSFW) và icon loại; loại đang chọn có ✓ (`Picker` inline trong `Menu`). Lựa chọn vẫn là `@AppStorage("shelfKindFilter")`.
- `ShelfKindFilter`: loại của từng sách xét `ForumNewsBookKindStore` trước (chủ đề / bài báo mở từ item `type: forum|news` của tiện ích khác loại — trước bị đếm theo loại tiện ích), thêm `menuKinds`, số mục theo loại, `forcesList`; `showsFilterBar` đổi tên `showsFilterMenu`.
- Chủ đề diễn đàn / bài báo trên Kệ / Lịch sử kiểu danh sách vẽ bằng `ShelfForumNewsRowView` (dáng `ForumNewsListRow` của Khám phá): chủ đề = avatar tròn 30 · tên đậm 2 dòng · "tác giả · nguồn" · "Đang đọc: Trang i/N"; bài báo = tên 3 dòng · "tác giả · nguồn" · ảnh 84×60 bên phải. Không có số trả lời / lượt xem / giờ (sách không lưu), không mờ "đã đọc"; ghim ⇒ 📌 cam đầu tên. Opt-in `forumNewsRows` của `ShelfBooksLayoutView` — Bộ sưu tập, Tìm trên kệ giữ hàng truyện.
- Đang lọc Diễn đàn / Tin tức ⇒ luôn kiểu danh sách như Khám phá (`forcesList`), dù kiểu hiển thị đang là lưới. "Tất cả" kiểu lưới: chủ đề / bài báo giữ thẻ lưới như cũ.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Menu có dòng phụ + ✓ chưa thử trên máy.

## [1.3.1310] - 2026-12-14

### docs: ghi bản LiveContainer đã sửa gốc lỗi cạn fd và vì sao bộ dọn cũ ít tác dụng

- Đọc mã `Dead10ccFix.m` của LiveContainer: lỗi mở file không đóng đã được sửa ở commit `bdc07ed9` (2026-10-17, "Fix mem leak in Dead10ccFix #1653", thêm `close(fd)` sau `fcntl(F_GETLKPID)`). Bản nightly 2026-12-05 (commit `5e25b290`) có bản sửa; bản ổn định mới nhất 3.8.0 (2026-07-17) chưa có ⇒ máy anh Bửu đang chạy bản còn lỗi. Ghi vào ghi chú "Cạn fd khi chạy Shared App" ở `AGENTS.md`.
- Lý do anh thấy bật "Tự dọn file mở thừa" ít tác dụng: trước 1.3.1308 bộ dọn chỉ được kích ở `playAudioData` (TTS tiện ích online và giọng dự phòng); vtts, VieNeu, NghiTTS phát qua `NghiAudioPlayerQueue` nên không bao giờ kích ⇒ nghe bằng trình đọc local (vtts là mặc định), nhạc, phim thì bộ dọn không chạy. Đồng hồ 60 giây của 1.3.1308 chữa đúng chỗ này. Không đổi code.

## [1.3.1309] - 2026-12-14

### fix: dọn fd lúc mở lại app giữ điều kiện tuổi, dọn khẩn chỉ khi hết fd

- 1.3.1308 dọn khẩn (đóng ngay đống ≥ 50 fd, không chờ 45 giây) cả lúc app quay lại màn hình với ≥ 1.000 fd. Lúc đó app còn chạy được và sắp đọc chương: một fd `.bin` vừa mở hợp lệ (chỉ-đọc, chưa đọc byte nào) nằm trong đống fd rò của cùng file có thể bị đóng trước khi đọc ⇒ lỗi đọc thoáng qua.
- Nay `record(event: "active")` chạy một lượt dọn **thường** (`sweepIfNeeded`, giữ điều kiện thấy từ ≥ 45 giây) rồi báo số đã dọn; dọn khẩn chỉ còn ở `noteOpenFailure` (đã hết fd thật). Bỏ hằng `urgentActiveThreshold`.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1308] - 2026-12-14

### fix: chạy Shared App trong LiveContainer không còn cạn fd khi phát âm thanh lâu ở nền

- Log anh Bửu (1.3.1304, phiên 13/12 22:38 → 14/12 08:03): 07:55 app hết 10.240 / 10.240 fd ⇒ nhập giọng "MC Tuấn Anh (k14 80k).vtts" ba lần báo file không đọc được, giọng nu-10 đóng sẵn cũng `model_io`, Google TTS lỗi 500 chuyển giọng dự phòng vtts không nạp được ⇒ tạm dừng đọc, sửa nghĩa 见光死 ở VP Chung không lưu, không đọc / ghi được chương, bìa, thông báo. Nhóm fd rò khớp hồ sơ lỗi `Dead10ccFix` của LiveContainer (chỉ cài khi app chạy Shared App / Multitask; anh xác nhận chạy Shared App, tắt thì không bị): `collator.dat` 1.700, `Dictionary.dat` 1.700, `default.metallib` 1.624, chương `.bin` 1.461, hai file clipboard 1.126, bản sao lưu tự động 733, `VietPhrase.dat` 729 — rò từ khoảng 06:55.
- Bộ "Tự dọn file mở thừa" (`FileDescriptorSweeper`, 1.3.521) chỉ chạy mỗi 20 đoạn TTS phát qua `playAudioData` ⇒ nhạc, phim, TTS đang lỗi / tạm dừng ở nền thì không dọn; lúc đã hết fd app chỉ chụp bảng fd rồi hỏng tới khi tắt hẳn.
- Sửa (`FileDescriptorCensus` + `FileDescriptorSweeper`): (1) **đồng hồ dọn** mỗi 60 giây trên queue của bộ đếm, chạy cả ở nền khi app còn được chạy, cùng luật cũ (đống ≥ 4 fd chỉ-đọc, chưa đọc byte nào của cùng một file, thấy từ ≥ 45 giây, chừa fd nhỏ nhất) — giữ thêm nhịp theo đoạn TTS; (2) **dọn khẩn** khi một lần mở file hỏng vì hết fd (`noteOpenFailure`, sau lần chụp bảng fd đầu phiên) và khi app quay lại màn hình với ≥ 1.000 fd: đống từ 50 fd trở lên đóng ngay, không chờ 45 giây (cách nhau ≥ 5 giây). Vẫn theo công tắc "Tự dọn file mở thừa"; lời "?" của công tắc ghi rõ Shared App.
- Log: `[FD] dọn khẩn (<lý do>): đóng N fd mở thừa · <file>×n…` (luôn ghi); dọn định kỳ không ghi từng lần (1.3.602 tắt log `[FD]` định kỳ) mà cộng dồn, báo `[FD] đã tự dọn N fd mở thừa từ lần báo trước · …` khi app quay lại màn hình (theo công tắc log).
- Không làm: gắn xattr `com.apple.runningboard.can-suspend-locked` để `Dead10ccFix` bỏ qua file (gần nửa số fd rò là file hệ thống, app không gắn được); không sửa LiveContainer.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy: cần một phiên nghe lâu ở nền chạy Shared App, bật log, xem không còn `[FD] FAILURE` và có dòng `[FD] đã tự dọn …`.

## [1.3.1307] - 2026-12-14

### fix: nút Nhật — bỏ tách họ tên khi cả từ không đọc được

- 1.3.1306 thêm một bước cuối cho `LocalNameFilterJapaneseGuess`: không chỗ tách nào qua luật, cả từ không đọc được ⇒ lấy chỗ tách điểm cao nhất mà hai nửa đọc được. Đo lại trên Names.txt: bước này **không thêm mục đúng nào** (tên đầy đủ 1.280 ⇒ 1.280, một từ 107 ⇒ 107), chỉ biến 57 mục "không phiên được" thành romaji sai (sai 486 ⇒ 493, 432 ⇒ 482). Ô nghĩa bị điền sai khó thấy hơn toast "không phiên được" ⇒ bỏ (Swift + bản tham chiếu `jp_phonetic_button.py`).
- Số đo sau khi bỏ: tên đầy đủ chưa có trong bảng đúng 65,8 % ⇒ 67,9 %, không phiên được 170 ⇒ 118; một từ chưa có 0,8 % ⇒ 16,2 %, không phiên được 332 ⇒ 123 (đúng +102, sai +107 — phần lớn tên Tây đọc bằng chữ phiên âm); mục đã có giữ 97,7 %; 0 mục đang đúng thành sai. Số đo trên cùng file đã dùng để chỉnh bảng chữ phiên âm (không có tập giữ riêng).
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1306] - 2026-12-14

### fix: nút Nhật đoán tên đúng hơn — chữ phồn thể / chữ Nhật, tách họ tên, chữ phiên âm kana

- Anh Bửu: "Đoán nghĩa nhật còn nhiều từ đoán ko đúng ko đc" (tự sửa tự duyệt). Đo nút [Nhật] (panel Dịch / màn Sửa từ) trên Names.txt của anh (mục `chữ Hán = Romaji` âm tiết Hepburn) + danh sách tên anime ⇒ bốn nhóm lỗi: (1) bảng tên Nhật lưu khoá theo `to_simplified` của `export_jp_names.py` ⇒ phần chọn viết phồn thể / chữ Nhật (愛 塚 宮 沢…) không tra được, còn chữ Nhật không có giản thể riêng được giữ dạng Nhật (徳 恵 黒 歩 蔵 穂…) nên truyện Trung viết 德 惠 黑 步 藏 穗 cũng hụt; (2) tên không ghép được họ + tên ra một từ dính (佐天泪子 ⇒ "Satenruiko"); (3) chữ phiên âm kana / tên ngoại (卡 玛 娜 斯…) không có cách đọc ⇒ "không phiên được"; (4) bảng `chars` chỉ có 2.068 chữ (冥 昴 牙 狼… thiếu) — cần dữ liệu mới, chưa làm.
- Chỉ đổi **đường nút** (`LocalNameFilterPhonetic.japaneseCore` ⇒ `LocalNameFilterJapaneseGuess`); phép ghép của bộ lọc (`compose` / `guess`, `jp_compose`, `SPEC`) và bảng tên Nhật đang ghim giữ nguyên — đường "Ưu tiên tên Nhật" của Lọc name local không đổi.
- `LocalNameFilterJapaneseCharForms`: tra theo nguyên chữ ⇒ đã **gấp** (1.178 cặp phồn thể / chữ Nhật ⇒ dạng khoá, OpenCC) ⇒ thêm **bí danh** (46 cặp chữ Trung ⇒ dạng Nhật bảng giữ: cặp OpenCC JPShinjitai mà chữ Trung gặp nhiều hơn trong VietPhrase, cộng 户戸 姬姫 渊渕 龙竜 岛嶋 富冨 岚嵐); chỉ giữ cặp có đích là chữ có trong bảng.
- `LocalNameFilterJapaneseKanaChars`: bảng tay chữ phiên âm ⇒ âm tiết (89 âm, ~170 chữ), chỉ dùng khi đoán theo chữ Hán hỏng: 卡卡西 ⇒ Kakashi, 阿斯玛 ⇒ Asuma.
- `LocalNameFilterJapaneseGuess`: ghép theo bảng trên từng dạng chữ; không ghép được ⇒ thử mọi chỗ tách họ | tên, nửa có trong bảng thì lấy, không thì đoán theo chữ Hán / chữ phiên âm; nhận chỗ tách khi có nửa ≥ 2 chữ trong bảng hoặc tên ≥ 4 chữ đọc trọn bằng chữ Hán, tên 3 chữ chỉ khi họ 2 chữ có trong bảng (美智子 không thành "Mi Tomoko"), cả từ đọc trọn bằng chữ phiên âm thì chỉ khi cả hai nửa có trong bảng; điểm: số nửa ≥ 2 chữ trong bảng, họ 2 > 3 > 1 chữ, số nửa trong bảng. Không chỗ tách nào qua ⇒ đoán cả từ; cả từ không đọc được ⇒ chỗ tách điểm cao nhất mà hai nửa đọc được.
- Bản tham chiếu + công cụ sinh bảng: `Tools/lac-export/jp_phonetic_button.py` (`--swift` sinh hai chuỗi của `CharForms`, `--eval=<Names.txt>` đo cũ / mới, `--try=`) — **đổi bảng tên Nhật thì sinh lại**.
- Đo (3.940 mục Hepburn của Names.txt): tên đầy đủ chưa có trong bảng đúng 65,8 % ⇒ 67,9 %, không phiên được 170 ⇒ 111; một từ chưa có trong bảng (phần lớn tên Tây) đúng 0,8 % ⇒ 16,2 %, không phiên được 332 ⇒ 73; mục đã có trong bảng giữ 97,7 %; **0 mục đang đúng thành sai**. Danh sách anime: 80,9 % ⇒ 82,9 %. Phần còn sai chủ yếu do bảng: thiếu cách đọc chữ và cặp họ tên nhiều cách đọc (我妻 Azuma / Agatsuma).
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1305] - 2026-12-14

### fix: mục lục Reader — viên "về chương đang đọc" cuộn đúng chương khi xếp giảm dần

- Anh Bửu: "fix lỗi đảo thứ tự chương, bấm nhảy về chương không đúng" — chốt lại: bấm viên "về chương đang đọc" ở mục lục Reader khi danh sách đang đảo thứ tự thì nhảy sai chương.
- Nguyên nhân (`ReaderChapterListView+List`): `ForEach(0..<total, id: \.self)` lấy **vị trí hiển thị** làm id hàng, còn `scrollToCurrentChapter` gọi `proxy.scrollTo(chỉ số chương)` (hàng có thêm `.id(chỉ số chương)`). `scrollTo` của `List` tra theo id của `ForEach` ⇒ xếp tăng dần hai số trùng nên đúng, xếp giảm dần thì rơi vào hàng đối xứng (đang đọc chương 10/500 ⇒ cuộn tới hàng thứ 10 = chương 491). Cú tự cuộn lúc mở mục lục (store nhớ thứ tự giữa các lần mở) dùng cùng hàm nên cũng sai theo.
- Sửa: cuộn tới `ChapterRowItem.id` (vị trí hiển thị); bỏ `.id(chỉ số chương)` ở hàng của danh sách đủ và kết quả tìm ⇒ mỗi hàng một danh tính. Không đổi id của `ForEach` sang chỉ số chương — mỗi lần ↓↑ `List` sẽ phải so lệch cả nghìn id trên main.
- Viên hiện / ẩn (`ChapterTOCVisibleRows`) đếm hàng theo **vị trí** thay chỉ số chương (`currentDisplayPosition`): bỏ `.id` thì ↓↑ không dựng lại hàng, các ô đang hiện không báo lại; kiểm lại khi `store.isAscending` / `store.totalCount` đổi. Sheet nghe giữ đếm theo chỉ số chương (id `ForEach` của nó là `\.index`, vốn đúng).
- Log `📑 [ReaderTOC] Cuộn tới chương đang đọc (<lý do>): chương N · vị trí i/tổng · tăng|giảm dần · đích M` (lý do: mở / mở lại / đổi chương / viên / viên, xoá tìm).
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy — nếu xếp tăng dần mà vẫn lệch thì là nguyên nhân khác (`List` ước lượng chiều cao hàng), xem dòng log trên.

## [1.3.1304] - 2026-12-13

### feat: giọng vtts tải thêm (nu-en, nam-1, Ngọc Huyền) từ kho dữ liệu — app chỉ đóng sẵn nu-10

- Anh Bửu: "bỏ giọng nữ mới vtts-vien-nuen-m-v0.13.q8.vtts và giọng nam song ngữ vi-en mới nhât, giọng mc lên repo data hugging face chung và chỗ tải vào trình chọn giọng tương tự vieneu", "ngọc huyền cũng đưa vào kho luôn, trong app chỉ còn 1 giọng nữ 10 build chung là được".
- Kho `raikiri1498/TangCongCacData` commit `717facf874073fb7e0fedbf5e7653f60a88464c2` thêm `tts/vtts/`: `vtts-vien-nuen-m-v0.13.q8.vtts` (release v0.13.0, Apache-2.0 — v0.14 đổi model sang phi thương mại), `vtts-vien-nam1-m-v0.11.q8.vtts` (release v0.11.0 — upstream không có bản nam vi-en mới hơn; lấy đúng byte bản đóng trong app tới 1.3.1134 từ lịch sử git), `vtts-ngochuyen-m-k6.q8.vtts` (CC BY-NC 4.0) + README + `SHA256SUMS` + `LICENSE` / `NOTICE` của vtts; README gốc của kho thêm mục `tts/vtts/`. Đã tải lại theo commit ghim, sha256 khớp cả 3. Header nu-en so với runtime ghim: cùng 33 tham số, 122 tensor, bộ token vi-en như nu-10.
- `VttsVoice`: `Source.downloadable(Download)` (tên file, sha256, kích thước) + `downloadRevision`; `bundled = [nu10]`, `downloadable = [nuEn, nam1, ngocHuyen]` (giữ id `ngoc-huyen`). `resolve` giữ giọng tải thêm kể cả chưa tải (máy đang chọn Ngọc Huyền không bị ghi đè); `resolvePlayable` — dùng ở `VttsTTSService` và tên giọng dự phòng — đọc bằng nu-10 khi chưa có file (log `chưa tải ⇒ đọc bằng nu-10`).
- `VttsVoiceDownloadRepository` (mới, chủ `FreeBook/TTS/VttsDownloads/`): tải qua `VieNeuTurboModelClient.transfer` (tiến độ, kiểm kích thước) vào file tạm → sha256 → `VttsRuntime.validateModel` → đặt vào thư mục; huỷ; xoá giọng đang dùng ⇒ dừng phiên, nhả handle, về nu-10. `VttsRuntime` nạp giọng tải thêm; báo thiếu file cho mọi giọng không đóng sẵn.
- Sheet chọn giọng vtts: mục "Tải thêm" giữa "Có sẵn trong app" và "Giọng của tôi" (⬇ / ■ + % / ▶ + 🗑, chưa tải không chọn được). Hàng "Giọng đọc": giọng tải thêm "Đã tải · 2,6 MB" hoặc dòng cam "Chưa tải dữ liệu giọng".
- Dung lượng: `TTS/VttsDownloads` tính vào dòng "vtts · N giọng tải thêm, tự nhập".
- IPA bỏ `vtts-ngochuyen-m-k6.q8.vtts` (~2,6 MB): xoá khỏi `Vendor/vtts/assets/vtts` + `LOCAL_SHA256SUMS`; `check_vtts_assets.sh` (`VOICES` chỉ nu-10, `assets/vtts/` đúng 2 file), bước Package IPA, comment `project.yml`; README + THIRD_PARTY_NOTICES của `Vendor/vtts`, `.claude/rules/tts-vtts.md`, `ci-release.md`, `storage.md`.
- Giọng MC Tuấn Anh **không** đưa lên kho công khai (giọng nhân bản người thật, chưa có đồng ý của chính chủ) — vẫn nhập bằng file `.vtts`.
- Chưa build (Windows) — CI kiểm biên dịch; chưa thử tải giọng trên máy.

## [1.3.1303] - 2026-12-13

### revert: gỡ trình đọc Siri giọng hay (Phím tắt) — máy đang chọn tự về vtts

- Anh Bửu: "không được, bỏ cách này đi, revert lại trình đọc siri qua phím tắt đi".
- Revert code của 1.3.1299–1.3.1302 (6425cf33, 09289f00, cd07553b, c50c7c07): bỏ trình đọc `siriShortcut`, máy chủ 127.0.0.1, hàng việc, thẻ cài đặt + hướng dẫn, `isRemoteEngine` / `remoteEngineIsOffline`, `ExtTTSService.synthesizeData(tool:…)`, script `Tools/siri-shortcut/`. Các đường remote / giọng dự phòng / phân loại trình đọc trở lại y như 1.3.1298. Entry CHANGELOG cũ giữ làm lịch sử.
- Mới: `SiriShortcutTTSRetirement` (khuôn `GoogleTTSRetirement`) — đầu `TTSManager.init`, máy đang chọn trình đọc này ⇒ vtts (giá trị sót sẽ bị `isExtensionTool` coi là TTS tiện ích không đường dẫn, không đọc được), xoá 5 khoá `siriShortcut*`; `BackupSettingsArchiver` chặn các khoá đó và đổi `ttsTool` của bản sao lưu thành vtts lúc khôi phục.
- `.claude/rules/tts.md`: thay đoạn mô tả bằng ghi chú "đã gỡ" (lý do, CI không ký được file phím tắt, đừng đề xuất lại).
- Chưa build (Windows) — CI kiểm.

## [1.3.1302] - 2026-12-13

### chore: gỡ workflow ký phím tắt — Mac của CI không đăng nhập iCloud nên không ký được

- Lượt chạy đầu của `siri-shortcut.yml` (1.3.1301, run 49074317182): file sinh đúng (`plutil -lint` OK, 14 hành động) nhưng `shortcuts sign` lỗi ở cả hai chế độ — `anyone`: "In order to do this, you must be signed into iCloud"; `people-who-know-me`: "Shortcuts are shared using iCloud. To share this shortcut, sign in to iCloud first". Runner GitHub không đăng nhập Apple ID được.
- Anh Bửu chọn tự dựng tay theo hướng dẫn trong app (không gửi file lên dịch vụ ký bên thứ ba HubSign) ⇒ xoá `.github/workflows/siri-shortcut.yml`. Giữ `Tools/siri-shortcut/build_shortcut.py` cho khi có Mac đăng nhập iCloud.
- `.claude/rules/ci-release.md`: ghi lỗi ký trên CI để đừng thử lại.

## [1.3.1301] - 2026-12-13

### feat: file phím tắt Tàng Công Các Siri dựng sẵn — script sinh file, CI ký trên Mac rồi gửi Telegram

- Anh Bửu: "tạo phím tắt rồi chia sẻ cho tôi đi" (không có Mac). iOS 15+ chỉ nhập file phím tắt đã ký, và chỉ ký được trên macOS (`shortcuts sign`).
- `Tools/siri-shortcut/build_shortcut.py`: sinh file `.shortcut` chưa ký (plist nhị phân) đúng vòng lặp của trình đọc "Siri giọng hay (Phím tắt)" — Chờ 2 s → Lặp lại 9999 { Lấy nội dung URL hỏi việc → lấy `text` → Nếu có giá trị { Tạo âm thanh nói từ văn bản → lấy `id` → Thay thế `/siri/next` bằng `/siri/audio` → POST file tiếng tới `…&id=<id>` } } → tự chạy lại chính nó. URL hỏi việc (chứa mã bí mật của máy) là **câu hỏi khi thêm**: iOS hỏi dán URL lúc thêm phím tắt. Có bước tự kiểm biến / khối Lặp – Nếu trước khi ghi.
- `.github/workflows/siri-shortcut.yml` (chạy khi đổi script / workflow trên `main`, hoặc chạy tay): sinh file → `plutil -lint` → `shortcuts sign` chế độ `anyone`, lỗi thì `people-who-know-me` (mỗi lượt cắt sau 180 s) → artifact `siri-shortcut` + gửi file đã ký qua Telegram kèm 3 bước cài; ký lỗi ⇒ tin báo kèm log, lượt chạy đỏ.
- Không có trong file: tự động hoá "Khi mở LiveContainer" (iOS không cho chia sẻ — anh tạo tay), giọng Siri (chọn sau khi thêm).
- Chưa kiểm: máy Mac của CI không đăng nhập Apple ID nên `shortcuts sign` có thể lỗi; khoá trong file theo trình biên dịch Cherri + tài liệu định dạng, chưa đối chiếu với file xuất từ máy thật — sai thì iOS báo lỗi lúc mở file hoặc hành động hiện ô trống.

## [1.3.1300] - 2026-12-13

### docs: ghi chú tts.md cho trình đọc Siri giọng hay (Phím tắt)

- `.claude/rules/tts.md`: đoạn mới "Siri giọng hay (Phím tắt)" ngay sau đoạn "Google Cloud TTS đã gỡ" — giao thức 127.0.0.1, hàng việc, đường phát remote, quyết định ở từng chỗ phân loại trình đọc (`isExtensionTool` / `isRemoteEngine` / `remoteEngineIsOffline`), phát âm dùng của Siri, thẻ Cài đặt TTS, các điểm chưa thử máy + rủi ro đã biết (timeout 7 s + hedge 3 s khi Siri chậm).
- Câu cuối đoạn Google ghi thêm: đường remote nay có cả trình đọc này.
- Session con của 1.3.1299 không sửa được `.claude/` nên session chính dán. Không đổi code.

## [1.3.1299] - 2026-12-13

### feat: trình đọc Siri giọng hay (Phím tắt) — phím tắt tạo tiếng Siri, app phát qua máy chủ 127.0.0.1

- Anh Bửu duyệt thiết kế 13/12: trình đọc **mới** "Siri giọng hay (Phím tắt)" (không phải công tắc dưới Siri), "Gắn luôn" (không màn thử), "Chỉ kiểu B" (phím tắt chỉ tạo tiếng). `AVSpeechSynthesizer` không có giọng Siri — chỉ app Phím tắt có, qua hành động "Tạo âm thanh nói từ văn bản".
- Giao thức (`Services/TTS/SiriShortcut/`):
  - `SiriShortcutHTTPServer`: máy chủ chỉ nghe 127.0.0.1, cổng cố định 41873 (sửa được ở Cài đặt TTS; dưới dải cổng tạm của iOS), mã bí mật sinh một lần, sai mã ⇒ 403. Bật khi chọn trình đọc này, tắt khi đổi trình đọc khác; lỗi ⇒ bật lại có giãn nhịp, về tiền cảnh ⇒ bật lại.
  - `GET /siri/next?token=…` long-poll ≤ 20 s ⇒ `{"id","text"}` / `{"idle":true}`; `POST /siri/audio?token=…&id=…` thân = file tiếng (m4a; nhận cả chunked / multipart) ⇒ luôn 200, `id` cũ thì bỏ.
  - `SiriShortcutJobHub`: hàng việc + người chờ; phím tắt không hỏi việc trong 8 s ⇒ báo "Phím tắt chưa chạy" **ngay** (không thử lại) để giọng dự phòng đọc; việc phím tắt đã nhận thì giữ 30 s cho lượt thử lại cùng chữ gộp vào.
  - `SiriShortcutTTSService`: áp từ điển phiên âm + "Phiên âm tiếng Nhật" **của Siri**, chữ toàn dấu ⇒ WAV im lặng.
- Phát qua **đường của TTS tiện ích** (tô đoạn, tạm dừng, tua, tốc độ, màn khoá, nạp trước 3 đoạn, hẹn giờ, sang chương, giọng dự phòng). Tổng hợp rẽ ở `ExtTTSService.synthesizeData(tool:…)`, sửa 5 chỗ gọi.
- Rà mọi chỗ phân loại trình đọc: `isExtensionTool` loại trình đọc mới (không có gói tiện ích); thêm `isRemoteEngine`; `TTSOnlineFallbackSettings.isOnlineTool` = `isRemoteEngine`; 4 chỗ kiểm mạng của giọng dự phòng miễn trình đọc này (`remoteEngineIsOffline`); nhánh riêng ở `loadParamsForCurrentTool` / `persist*` / `resetPrefetchSettings`; `RemoteTTSAttemptPolicy` không thử lại `SiriShortcutTTSError`; tên trình đọc ở toast lỗi, log phiên, hub Cài đặt.
- Cài đặt TTS: mục "Siri giọng hay (Phím tắt)" trong menu Trình đọc (sau Siri); hàng giọng mở phím tắt để đổi giọng; thẻ "Phím tắt" (trạng thái kết nối cao cố định, Chạy phím tắt, tên phím tắt, hai URL + mã bí mật có nút chép, cổng, "Hướng dẫn tạo phím tắt" từng bước + tự động hoá "Khi mở LiveContainer"); "Khi giọng online lỗi"; Phát âm dùng từ điển của Siri; bộ đệm chỉ độ dài đoạn (mặc định 300).
- Log `🗣️ [SiriShortcut]` (kết nối / mất kết nối, lượt, số ký tự, số byte, độ trễ; lỗi có `❌`; không ghi chữ chương). Khoá mới `siriShortcut*` tự vào sao lưu.
- Ghi chú phân hệ cho `.claude/rules/tts.md` để ở thư mục ghi chú chung (session con không sửa được `.claude/`). Chưa đẩy entry cũ nhất sang archive lần này (file chính 31 entry).
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. **Chưa thử trên máy** — ba điều chỉ máy thật trả lời: hành động tạo tiếng có chọn được giọng Siri không, phím tắt có chạy lâu ở nền / khi khoá màn hình không, app Phím tắt có gọi được `http://127.0.0.1` không.

## [1.3.1298] - 2026-12-12

### fix: nhập diễn đàn / tin tức từ trình duyệt — màn đọc không còn hiện lên rồi tự đóng

- Anh Bửu: "nhập tin tức/diễn đàn từ browser thì không vào xem tin hay topic được (kiểu hiển thị lên rồi out ra)".
- Nguyên nhân (đọc code, chưa có log):
  - `BypassWebView.importBook` gọi `onImport` rồi mới `dismiss()`.
  - Chỗ nhận gọi `ContentDetailRouter.openIfVideo` ngay trong lượt đó. Lúc ấy SwiftUI chưa đóng cover nên màn trên cùng vẫn là trình duyệt, chưa `isBeingDismissed`, và bộ thử lại của presenter không bắt được.
  - Màn đọc diễn đàn / tin tức (UIKit toàn màn) chồng lên trình duyệt, rồi cover đóng kéo theo mọi màn chồng trên nó.
  - Màn xem phim và màn nghe mở từ trình duyệt cùng đường nên có thể dính cùng lỗi. Comment cũ "tự chờ cover trình duyệt đóng" là sai.
- Sửa: modifier mới `.importBrowserCover(isPresented:browser:onImport:)` (`Views/Common/Browser/ImportBrowserCoverModifier.swift`).
  - Nút "Nhập" chỉ ghi lại mục cần mở. Việc mở chạy trong `onDismiss` của cover, tức khi trình duyệt đã đóng hẳn.
  - Đóng trình duyệt mà không nhập ⇒ không làm gì.
  - Log `🌐 [BrowserImport] Nhập <host> qua <tiện ích> ⇒ chờ trình duyệt đóng` / `Trình duyệt đã đóng ⇒ mở …`.
- Áp cho cả 5 trình duyệt có nút Nhập:
  - Kệ "+" → Mở trình duyệt (`ShelfView`): bỏ `navigationDelay` của `openImportedBook`.
  - Trình duyệt của màn Cấu hình tiện ích (`ExtensionConfigView+Browser`): bỏ chờ 0,3 s.
  - Trình duyệt nguồn của Khám phá (`DiscoveryView`): bỏ chờ cố định 0,3 s.
  - "Mở bằng trình duyệt" ở Chi tiết (`BookDetailActionSheetModifier`) và ở Reader (`ReaderView`).
- `comic-video.md`: trình duyệt nhập mới dùng modifier này.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1297] - 2026-12-12

### fix: giữ khung video tại chỗ — ba chốt chặn để không tự gây nhảy, log mốc bấm ▶ và lần cuộn bằng code

- Tiếp 1.3.1296. Rà lại thấy `RichInlineVideoAnchor` có hai đường tự gây nhảy:
  - Video vẫn phát khi đã cuộn khỏi màn, vì hàng của bài dài chưa bị gỡ. Ảnh phía trên chỗ đang đọc tải xong thì bộ giữ kéo luôn chỗ người đọc.
  - `LazyVStack` ước lại cao hàng hàng nghìn pt. Log 1.3.1295 có lần −27147 pt, −5141 pt, −5322 pt — không phải ảnh về. Nếu lượt ước lại nằm trên video mà `scrollPosition` bù ở lượt khác, bộ giữ cộng thêm một cú nhảy lớn.
- Ba chốt chặn trong `RichInlineVideoAnchor.update`. Bỏ qua và đếm lý do vào `RichScrollJitterLog` khi:
  - khung khuất ở mẫu trước (mẫu đo thêm `height`);
  - lệch trên màn khác lệch trong nội dung, tức đã có ai bù một phần;
  - lệch quá 2 × cao màn.
- Log thêm:
  - `🎞️ [RichVideo] Bấm ▶ phát tại chỗ (host, khung giữ đứng yên: true/false)` — mốc xem bài nhảy ngay lúc bấm hay về sau;
  - `📜 [ForumScroll] Cuộn tới bài / khối …` mỗi lần màn cuộn bằng code (mở lại, nhảy trang, theo câu TTS);
  - `🎧 [ForumTTS] Theo câu đang đọc ⇒ cuộn tới trang P, mục i` khi cú cuộn đó do TTS.
  - Dòng `🎞️ [RichVideo]` thêm "bỏ qua vì khuất / đã có bù / lệch quá lớn".
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1296] - 2026-12-12

### fix: video tại chỗ — khung đang phát đứng yên khi ảnh phía trên tải xong, ô chờ ảnh đúng cỡ khi hàng dựng lại

- Anh Bửu: "Fix lỗi bấm xem video scroll bị chạy bậy, đã fix 1 lần rồi nhưng không thành công" (lần sửa thứ ba, sau 1.3.1282 / 1.3.1283), kèm log bản 1.3.1295. Log: lúc video tại chỗ phát, chiều cao bài đổi liên tục khi **không ai cuộn**, mỗi lần chủ yếu +100 đến +440 pt, vị trí cuộn không nhảy lần nào, không có dòng "đầu màn hình nhảy ngược", không có `📜 [ForumScroll]`. Bản theo câu TTS cũng không kéo bài (nó cuộn bằng `scrollTo` không hiệu ứng ⇒ sẽ hiện thành "vị trí nhảy"). Suy ra (chưa xác nhận trên máy): ảnh khối tải xong đổi ô chờ 180pt thành ảnh thật (~620pt với ảnh dọc ⇒ +440). `scrollPosition(id:)` chỉ giữ **đầu bài** đầu màn hình, nên ảnh nằm trên video trong cùng một bài đẩy video xuống mà vị trí cuộn không đổi. Mở chủ đề xong 3 giây anh đã bấm ▶, lúc đó ảnh của bài đầu còn đang tải.
- `RichInlineVideoAnchor` (mới) — kiểu "scroll anchoring" của trình duyệt:
  - Mỗi lần bố cục đổi, khung đang phát đo vị trí của mình trong nội dung (hệ toạ độ màn khai bằng `richInlineVideoContent()`: diễn đàn, bài báo) và vị trí trên màn (`.scrollView`).
  - Vị trí trong nội dung đổi, vị trí trên màn cũng đổi theo ⇒ cộng phần lệch vào `contentOffset` của `UIScrollView`, video về đúng chỗ cũ.
  - Không bù khi:
    - ngón tay đang chạm, đang trôi quán tính, hoặc đang cuộn có hiệu ứng;
    - bề ngang đổi (xoay màn);
    - mẫu đo đầu tiên sau khi khung hiện.
  - Cuộn bằng code chỉ đổi vị trí trên màn nên không bị cản.
  - Chốt an toàn: bù quá 8 lần trong 1 giây ⇒ thôi giữ, ghi một dòng log.
  - iOS 18+.
- Ô chờ đúng cỡ:
  - `RichImageCache` nhớ cỡ điểm ảnh của mọi ảnh đã tải, không bao giờ nhả (khác `NSCache` 120 ảnh). Ảnh bị nhả rồi hàng dựng lại ⇒ ô chờ đúng cỡ, cùng bố cục với ảnh thật (`RichRemoteImage.sized`).
  - Khung video lấy tỉ lệ poster từ cỡ đã nhớ khi poster đã bị nhả.
  - Đoạn có ảnh to cạnh chữ (`RichInlineParagraphView`) dựng sẵn khối ảnh dưới đoạn từ cỡ đã nhớ. Trước đây khối ảnh chỉ được chèn sau lượt tải, mỗi lần hàng dựng lại.
  - Ảnh **lần đầu** tải vẫn đi từ ô 180pt; video đang phát thì đã có bộ giữ khung ở trên.
- Log chẩn đoán tách sang `RichScrollJitterLog`, thêm các số còn thiếu ở dòng `🎞️ [RichVideo]`:
  - cao nội dung đổi lúc đứng yên / lúc cuộn;
  - số ảnh về sau ô chờ 180pt;
  - số lần giữ khung video đứng yên;
  - số lần vị trí nhảy lúc đứng yên (không tính lần bù của bộ giữ).
  - Không phát video thì vẫn ghi khi bài đổi cao lúc đứng yên, gắn nhãn "Không phát video", để có mốc so sánh.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1295] - 2026-12-12

### fix: thẻ Âm lượng — đóng Cài đặt TTS là đoạn kế đã nạp sẵn nạp lại theo mức mới

- Tiếp 1.3.1294: Cài đặt TTS tạm dừng đọc, đổi Âm lượng không đổi khoá tổng hợp nên đóng màn chỉ phát tiếp ⇒ đoạn đang dở **và** đoạn kế đã nạp sẵn trong hàng đợi offline (nhân theo mức cũ) đều còn mức cũ, phải sang đoạn thứ hai mới nghe khác — lúc kéo cho ngang tai với giọng online dễ tưởng "không ăn".
- `TTSSettingsPauseSession` ghi mức Âm lượng của trình đọc chính lúc mở; đóng mà khác ⇒ `TTSManager.reloadPreparedNextAfterVolumeChange()` (`+OfflineVolume`): bỏ đoạn kế đã nạp sẵn rồi nạp lại từ tiếng gốc còn trong `preloadedData` (bàn giao mới xoá) qua `prepareNextNghiAudioIfPossible` (bỏ `private`, số dòng `TTSManager.swift` không đổi). Chỉ khi hàng đợi đang phát — lúc tạm dừng, bỏ đoạn kế làm hàng đợi quên trạng thái tạm dừng. Đoạn đang đọc dở vẫn giữ mức cũ tới hết đoạn.
- Đoạn giọng dự phòng không cần: trình phát online tạo player mới cho mỗi đoạn (đoạn dự phòng chèn giữa lúc online chậm cũng được đánh dấu theo từng đoạn ⇒ vẫn nhân). Giải thích sau "?" của thẻ sửa theo.
- Log `🔊 [TTSVolume] Mức <tool> đổi ⇒ nạp lại đoạn kế N theo mức mới`.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa nghe thử trên máy.

## [1.3.1294] - 2026-12-12

### feat: TTS — thẻ Âm lượng cho vtts, NghiTTS, VieNeu: nhân mẫu tiếng lúc phát, áp cả giọng dự phòng và nút thử giọng

- Anh Bửu: "thêm điều chỉnh âm lượng cho các tts offline" — giọng offline làm dự phòng cho giọng online to nhỏ không đều, anh tự kéo cho đều ("Anh tự kéo", không tự cân mức). Mockup đã duyệt: https://claude.ai/artifact/7ZzV3mCYhcTzJd5iFP432P.
- Thẻ "Âm lượng" (`TTSOfflineVolumeSection`) ngay dưới thẻ Tốc độ của Cài đặt TTS (trình đọc là vtts / NghiTTS / VieNeu) và của màn Giọng dự phòng; hai màn chung một mức mỗi trình đọc. 10–150 %, bước 10, mặc định 100 %, ↺ về 100 %, giải thích sau "?". Siri / TTS tiện ích không có thẻ.
- `TTSOfflineVolumeSettings`: khoá **mới** `ttsOfflineVolumePercentVtts` / `…Nghitts` / `…Vieneu` (VieNeu Nano, Turbo, đọc lai chung một mức); khoá sót `ttsVolumeOffsets` của 1.3.1047–1049 không dùng lại. Chữ đầu viết thường ⇒ sao lưu cài đặt tự mang theo.
- `TTSPlaybackVolumeStage`: nhân **mọi** mẫu PCM16 của WAV ngay trước khi tạo `AVAudioPlayer` (không dùng `AVAudioPlayer.volume`), ở mọi mức kể cả dưới 100 %; trên 100 % ghìm đỉnh mềm về −1 dBFS (`TTSPeakLimiter` — cùng phép tính bước 3 của `VttsLoudness`, cực tiểu trượt O(n); đối chiếu bằng Python trên 200 mẫu ngẫu nhiên: trùng bản cũ). WAV không phải PCM16 ⇒ để nguyên. 100 % ⇒ không đụng gì.
- Chỗ nhân (`TTSManager+OfflineVolume`, `TTSManager.swift` chỉ đổi biểu thức tại chỗ — số dòng không đổi): hàng đợi offline (`start` / `prepareNext`), trình phát online **chỉ** cho đoạn do giọng dự phòng đọc (kể cả đoạn dự phòng chèn giữa khi online chậm — tiếng online không đụng), nút ▶ thử giọng NghiTTS / vtts / VieNeu.
- Không vào khoá tổng hợp / `TTSSettingsSnapshot` ⇒ đổi mức không tổng hợp lại, tiếng đã có trong bộ đệm giữ nguyên; mức mới áp từ đoạn đưa vào trình phát sau đó (đoạn kế đã nạp sẵn trong hàng đợi giữ mức cũ).
- Log `🔊 [TTSVolume] Đoạn N trình đọc|dự phòng <tool> ×hệ số ghìm=… mẫu=… ms` (theo công tắc log) — bước nhân chạy trên main lúc đưa đoạn vào trình phát, dòng này cho biết tốn bao nhiêu.
- `TTSSettingsSliderRow` thêm tham số `valueText` (thẻ Âm lượng hiện "100%" thay kiểu "1,0×"). Ghi chú: `.claude/rules/tts.md` (đoạn Âm lượng mới), `AGENTS.md` (event center nghe qua `events()` — `PresentationEventChannel` của 1.3.1293).
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa nghe thử trên máy.

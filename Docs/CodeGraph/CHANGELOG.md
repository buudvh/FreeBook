# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1227] - 2026-12-05

### fix: "Giọng đọc" của sheet nghe TTS mở Cài đặt TTS toàn màn như màn Trợ lý AI — sheet nghe không còn bị thu nhỏ, giật khi đóng

- Anh Bửu 2026-12-05: "cho giọng đọc hiển thị full màn, kiểu giống AI ấy" (duyệt bản diễn đạt, chọn tông "Tối như hiện giờ"). Nối tiếp 1.3.1226: Cài đặt TTS mở bằng `.sheet` (`NavigationStack`, nấc `.large`) chồng lên sheet nghe ⇒ iOS đẩy sheet nghe lùi ra sau (thu nhỏ), đóng thì giật — cùng lỗi Hẹn giờ · mục lục cũ.
- `TTSQuickControlSheet`: nút "Giọng đọc" ⇒ `fullScreenCover` (thay `.sheet` + `.appGlassSheet()`), gắn tường minh `.environment(\.colorScheme, .dark)` để giữ tông tối của sheet nghe. Đóng xong về lại sheet nghe đứng yên bên dưới.
- `TTSSettingsSheet` (vỏ, giữ tên cho khỏi đổi tên file): truyền `dismiss` của cover xuống `TTSSettingsView(onClose:)`; bỏ `.presentationDragIndicator` (cover không vuốt đóng được); nền đặc `systemGroupedBackground` phủ cả vùng an toàn (luật "Màn toàn màn thay sheet" — màn có sheet con); bỏ `@ObservedObject ttsManager` không dùng (vỏ thôi dựng lại theo mỗi thay đổi của `TTSManager`). Phiên tạm dừng vẫn khép ở `onDisappear` của vỏ.
- `TTSSettingsView`: thêm `onClose` (mặc định `nil`) ⇒ nút ⌄ `HeaderLeadingIconButton` trước tiêu đề "Cài đặt TTS" (`.pageTitle(_:style:leadingIcon:)`, như màn Trợ lý AI / Lọc name local); trang đẩy ở tab Cài đặt không truyền ⇒ không đổi.
- Comment cập nhật: `TTSQuickControlSheet`, `TTSSettingsPauseSession`. Ghi chú `.claude/rules/ui-conventions.md` (danh sách "Màn toàn màn thay sheet") cần thêm Cài đặt TTS — đề xuất ở ghi chú chung cho session chính.
- `check_architecture.py`: chỉ còn violation cũ của `JSDom.swift`. Chưa build trên macOS (máy Windows), chưa thử trên máy.

## [1.3.1226] - 2026-12-05

### fix: sheet nghe TTS không còn bị thu nhỏ khi mở Hẹn giờ / Mục lục — hẹn giờ thành popup giữa màn, Mục lục thành sheet riêng nấc cố định 0,88

- Anh Bửu 2026-12-05: "khi mở mục lục và hẹn giờ từ sheet nghe truyện mini, màn hình dưới luôn bị thu nhỏ lại, dẫn đến khi đóng sheet có độ giật nhất định"; rồi "tách hẳn màn hẹn giờ và màn mục lục ra", "hẹn giờ hiển thị kiểu popup đi", "thêm header để hiển thị thời gian còn lại và hủy. header nhỏ thôi" — duyệt mockup https://claude.ai/artifact/EybPZ7G447FMUWmHk5RXrM ("Ổn, làm luôn").
- Nguyên nhân (suy từ code, chưa có log máy): sheet Hẹn giờ · mục lục cũ dùng `.fittedSheet("Hẹn giờ · mục lục TTS", 710)`; `FittedScrollSheetProbe` lấy scroll view lớn nhất, không xét chiều cuộn ⇒ đo trúng khung trang ngang của `TabView(.page)` ⇒ số nhớ ≈ chiều cao sheet đang hiện + vùng vạch home (~34) ⇒ mỗi lần mở cao thêm tới toàn màn (kéo tay lên `.large` một lần cũng nhớ toàn màn). Sheet chồng lên sheet nghe mà ở nấc toàn màn ⇒ iOS đẩy sheet nghe lùi ra sau (thu nhỏ), đóng thì phóng lại ⇒ giật.
- ⏱ của sheet nghe mini ⇒ **popup giữa màn** `TTSSleepTimerPopup` + `.ttsSleepTimerPopup(isPresented:)` (`TTSSleepTimerPopupModifier`, khuôn `SaveChoicePopupModifier`: `fullScreenCover` nền trong, mở / đóng không hiệu ứng trượt, lớp tối 45%, thẻ kính bo 16 rộng tối đa 360, chạm ngoài thẻ ⇒ đóng; gắn ở gốc `body` của `TTSQuickControlSheet`). Header nhỏ cao 32: "Hẹn giờ tắt" + "Chưa hẹn" / "Còn m:ss" (đếm ngược) / "Dừng khi hết chương", có viên "Hủy" khi đang hẹn — chữ theo `timerMode`, không theo badge. Chọn mốc / "Hẹn giờ N phút" ⇒ hẹn rồi đóng; "Hủy" ⇒ huỷ hẹn giờ, popup vẫn mở. Màn thấp quá ⇒ thẻ cuộn (`ViewThatFits`).
- "Mục lục" ⇒ **sheet riêng** `TTSQuickChapterListSheet` (đổi tên từ `TTSQuickTimerSheet`): header bìa `TTSQuickChapterListHeader` (đổi tên từ `TTSQuickTimerHeader`, bỏ dải đồng hồ trên bìa + nút "Hủy", tự giữ reader bìa / tên ⇒ đếm ngược không dựng lại danh sách) → `ChapterTOCPanelHeader` ("Mục lục (N chương)" + ↓↑ + ô tìm luôn hiện, như mục lục Reader) → `TTSQuickChapterList` (đổi tên từ `TTSQuickTimerChapterList`; bỏ ô tìm ẩn + nút 🔍 nổi, nhận chữ tìm / thứ tự từ sheet, đảo thứ tự sau khi lọc, đổi thứ tự ⇒ cuộn lại tới chương đang phát; giữ nguyên `List` không `.id`, dịch tên trong hàng, lọc ngoài main sau 250 ms). Nấc **chỉ** `.fraction(0.88)` — không `.large`, không đo. Luồng chọn chương giữ nguyên (đóng sheet Mục lục xong mới báo `onOpenChapter`).
- Bỏ thanh tab con, hàng tên chương chạy chữ (`MarqueeText`) và nút ⚙ của sheet cũ ⇒ gỡ `TTSSettingsSheetHost` và cờ `TTSManager.showingSettingsSheet` (không còn ai bật; `TTSRootPresentationReader` bỏ trường + sink tương ứng). Cài đặt TTS vẫn mở bằng "Giọng đọc" của sheet nghe; phiên tạm dừng vẫn khép ở `TTSSettingsSheet.onDisappear`.
- `SleepTimerOptionsView` thêm `scrolls` (mặc định `true` ⇒ hẹn giờ phim / nhạc `MediaSleepTimerSheet` không đổi); popup truyền `false` (không `ScrollView`, không lề riêng).
- Comment cập nhật: `TTSQuickControlSheet`, `TTSChapterListReader`, `TTSSettingsPauseSession`, `TTSSettingsSheet`, `ReaderView.readerChapterListSheet`, `TTSManager.displayTitle(for:)`. Ghi chú `.claude/rules/` (ui-conventions, floating-pills, tts) cần sửa theo — session con không sửa được thư mục `.claude`, đề xuất ghi ở ghi chú chung cho session chính.
- File mới / đổi tên ⇒ chạy lại `xcodegen generate` khi build local (CI tự chạy). `check_architecture.py`: chỉ còn violation cũ của `JSDom.swift`. Chưa build trên macOS (máy Windows), chưa thử trên máy — việc "sheet 0,88 chồng lên sheet nghe không làm sheet nghe lùi" là hành vi iOS, chưa kiểm trên máy. "Giọng đọc" mở Cài đặt TTS (`NavigationStack`, nấc `.large`) vẫn có thể làm sheet nghe lùi — chưa sửa ở đây.

## [1.3.1225] - 2026-12-05

### chore: ScheduledAutoJobsRunner import Observation tường minh như các type @Observable khác; ghi chú playlist bỏ câu "màn xem phim không truyền rowSize"

- `ScheduledAutoJobsRunner.swift` thêm `import Observation` (quy ước của repo: mọi type `@Observable` import tường minh, không trông vào module khác kéo theo).
- `audio-playlist.md`: câu cũ "màn xem phim dùng chung hàng này, không truyền `rowSize`" đã sai từ 1.3.1223 ⇒ trỏ sang `comic-video.md`.
- Không đổi hành vi. Chưa build trên macOS (máy Windows) — kiểm bằng CI.

## [1.3.1224] - 2026-12-05

### fix: việc tự động theo lịch (sao lưu, dọn truyện lâu không đọc, dọn dung lượng, kiểm chương mới) kiểm lại khi quay lại app và mỗi 15 phút khi app đang mở

- Anh Bửu 2026-12-05: "vì sao mấy việc tự động khi đến giờ như sao lưu lại không tự chạy, chỉ khi tôi tắt mở lại máy chạy"; duyệt cách làm Javis trình lại ("Đúng, làm cả hai luôn").
- Nguyên nhân: ba việc chỉ nằm trong `.task` lúc `MainTabView` dựng lần đầu, còn kiểm chương mới chỉ chạy trong `.task` lúc Kệ hiện. App để chạy qua giờ hẹn (LiveContainer giữ app sống trong nền) thì không tới lượt cho tới khi tắt hẳn app rồi mở lại.
- `ScheduledAutoJobsRunner` mới (`Sources/Views/`, `@MainActor @Observable`) chạy một **lượt** (ba việc song song như trước, mỗi việc tự hỏi policy, chưa tới kỳ thì về ngay):
  - lúc mở app (một lần mỗi tiến trình);
  - mỗi lần **quay lại từ nền** — cờ đặt ở `.background`, dùng ở `.active`; kéo Trung tâm điều khiển hay màn chuyển app chỉ qua `.inactive` nên không tính;
  - mỗi **15 phút khi app đang hiện**; vào nền là dừng nhịp, không kiểm trong nền để khỏi tranh với TTS / phim.
- Lượt trước còn chạy ⇒ bỏ lượt mới.
- Việc nào hết nhịp hoãn (25 / 40 / 45 s) mà app đã vào nền ⇒ bỏ lượt, không đánh dấu kỳ. Chốt `isAppInForeground` nằm ở sao lưu / dọn truyện; dọn dung lượng dùng tham số mới `shouldProceed` của `StorageAutoCleanupCoordinator.runIfDue`. Việc đã bắt tay làm thì chạy xong.
- `runAutomaticBackupIfDue` / `runStaleBookCleanupIfDue` dời từ `MainTabView` sang `ScheduledAutoJobsRunner+Jobs`, giữ nguyên nội dung toast.
- Kệ kiểm chương mới lại khi `passToken` tăng (lượt quay lại app / theo nhịp), qua `ShelfView` `onChange` + Task rời. Cửa giãn cách / giờ chọn của `NewChapterCheckPolicy` vẫn áp; `autoCheck` đang chạy thì lượt chồng trả `nil`.
- Lời nhắc "Tự động sao lưu đang bật nhưng chưa cấu hình Telegram" (chỉ bật Telegram) giãn 24 giờ như lời nhắc Drive (`DriveAutoBackupPolicy.shouldWarnTelegramNotConfigured`). Không giãn thì sẽ thành toast lỗi mỗi lượt kiểm. Đường bấm tay vẫn báo ngay.
- Kèm theo (1.3.1223): danh sách xổ ở màn xem phim, khi chưa đo được khung, ước lượng theo bề ngang màn thật trừ lề, thay cho 343 pt cố định. Nhờ vậy máy rộng không lật từ "hiện hết" sang khung cuộn ở khung hình đầu.
- Giới hạn: app bị tắt hẳn thì không có gì chạy được (iOS).
- Tài liệu: `storage.md` có đoạn "Việc tự động theo lịch khi app đang mở"; `ui-conventions.md` trỏ khuôn toast sang `ScheduledAutoJobsRunner`.
- Kiểm tra:
  - `check_architecture.py` vẫn chỉ đỏ vi phạm cũ `JSDom.swift`.
  - Chưa build trên macOS (máy Windows), kiểm bằng CI.
  - Chưa thử trên máy. Kiểm bằng log `⏰ [AutoJobs]` (cần bật log).

## [1.3.1223] - 2026-12-05

### feat: danh sách playlist xổ dưới dải "Playlist" ở màn xem phim theo Kiểu hiển thị của loại Video

- Anh Bửu 2026-12-05: "hiển thị playlist trong trình phát dọc giống config kiểu hiển thị"; duyệt cách hiểu Javis trình lại ("Đúng, làm cả hai luôn").
- `VideoWatchPlaylistQueueList` đọc `BookListLayoutPreferences.layout(for: .video)` — cùng cài đặt với Kệ chip Video và trang chi tiết playlist phim; màn xem không có nút đổi kiểu. Danh sách: hàng `PlaylistItemRow` truyền "Cỡ dòng" (bìa ngang + chữ phóng theo nấc). Lưới / Chỉ bìa: `LazyVGrid` thẻ `PlaylistItemGridCard` bìa 16:9 theo số cột (đệm 8 trong khung), mục đang phát viền màu nhấn + vòng loa.
- Giữ: khung tối đa 310 pt cuộn bên trong, xổ ra / đổi mục thì cuộn tới mục đang phát, chạm ⇒ `jumpVideo(to:)`. Chọn hiện hết hay khung cuộn bằng **ước lượng** chiều cao (hàng Danh sách theo bìa / cỡ chữ của nấc; lưới theo bề ngang khung đo bằng `GeometryReader` nền, chưa đo ⇒ 343 pt) — không đo nội dung nên không giật lúc xổ. `PlaylistItemRow.coverHeight(for:)` mở ra cho phép ước lượng.
- Màn nghe nhạc không đổi.
- `check_architecture.py` vẫn chỉ đỏ vi phạm cũ `JSDom.swift`. Chưa build trên macOS (máy Windows) — kiểm bằng CI; chưa thử trên máy.

## [1.3.1222] - 2026-12-05

### feat: danh sách bài / tập trong playlist theo Kiểu hiển thị của loại Video / Âm thanh, ngăn kéo playlist thêm Kiểu hiển thị và bộ lọc NSFW

- Anh Bửu 2026-12-05: "danh sách phim, nhạc trong playlist chưa theo config kiểu hiển thị"; duyệt cách hiểu Javis trình lại và thêm "ngăn kéo có các option không hiển thị nsfw/hiển thị tất cả/chỉ nsfw".
- `PlaylistDetailView` đọc `BookListLayoutPreferences` theo loại playlist: video ⇒ scope Video, nhạc ⇒ scope Âm thanh (cùng cài đặt với Kệ khi chọn chip loại đó, Cài đặt › Kiểu hiển thị danh sách ghi rõ "cả playlist video / nhạc"). Danh sách: `PlaylistItemRow` có `rowSize` — bìa (cao 52 ở nấc mặc định, phóng theo tỉ lệ bìa Kệ) và chữ theo "Cỡ dòng", nấc gọn tên một dòng; panel theo nấc. Lưới / Chỉ bìa: `ScrollView` + `LazyVGrid` theo số cột, thẻ mới `PlaylistItemGridCard` (bìa `RemoteCoverImage` 16:9 / 1:1; Lưới: tên 2 dòng + "số thứ tự · nghệ sĩ / tên phim"; Chỉ bìa: dải chữ `CoverCaptionStrip`; mục đang phát viền màu nhấn + vòng loa), đầu trang + hàng nút phát ở trên lưới, nhấn giữ thẻ ⇒ "Xoá khỏi playlist". Đang "Sắp xếp lại" luôn hiện kiểu danh sách (kéo tay nắm cần `List`).
- Ngăn kéo `…` của trang chi tiết: thêm "Kiểu hiển thị" (mở `BookListLayoutSheet` của scope tương ứng) và nhóm "NSFW" ba lựa chọn Không hiển thị NSFW / Tất cả / Chỉ NSFW — chính bộ lọc NSFW của Kệ (`ShelfNsfwFilterState`, đồng bộ công tắc NSFW chung như cũ), tách thành view dùng chung `ShelfNsfwFilterDrawerRows` (ngăn kéo Kệ dùng lại; bỏ `ShelfView+NsfwFilter.swift`).
- Mục playlist hiện theo bộ lọc đó ở trang chi tiết và thẻ tab Playlist (`ShelfNsfwFilter.visibleItems(of:)` → `PlaylistRepository.visibleItems(of:includeNsfw:onlyNsfw:)`; "Chỉ NSFW" mà công tắc chung tắt ⇒ không còn mục). Đầu trang ghi "Đang ẩn N mục không phải NSFW" khi ở Chỉ NSFW; bộ lọc ẩn hết mục ⇒ "Không có … nào để hiện" thay vì "Playlist chưa có …".
- Phát từ trang đang "Chỉ NSFW" chỉ phát mục NSFW: `PlaylistPlaybackLauncher.play(onlyNsfw:)` → `startAudio` / `startVideo(onlyNsfw:)` → `PlaylistPlaybackQueue.onlyNsfw` (giữ qua `refresh`); `AudioPlaylistQueueList` / `VideoWatchPlaylistQueueList` lọc theo cờ của hàng đợi.
- Không đổi: lưới thẻ 2 cột của tab Playlist (không theo kiểu hiển thị), dải playlist ở màn nghe / màn xem phim (cỡ hàng cũ).
- `check_architecture.py` vẫn chỉ đỏ vi phạm cũ `JSDom.swift`. Chưa build trên macOS (máy Windows) — kiểm bằng CI; chưa thử trên máy.

## [1.3.1221] - 2026-12-04

### docs: README bỏ Google Cloud TTS khỏi bảng engine và dòng API key; allowlist kiến trúc bỏ mục của GoogleTTSService đã xoá

- Rà sót sau 1.3.1220 (gỡ Google TTS): `README.md` còn hàng "Google Cloud TTS" trong bảng engine TTS, dòng "API key Google TTS" ở phần build và chữ "Google" trong cây thư mục `Services/TTS/` (thay bằng vtts) — bỏ.
- `Scripts/architecture_allowlist.json` còn miễn trừ `MULTI_PRIMARY_TYPES` cho `Sources/Services/TTS/Google/GoogleTTSService.swift` (file đã xoá) — bỏ. `check_architecture.py` vẫn chỉ đỏ vi phạm cũ `JSDom.swift`.
- Không đổi code Swift.

## [1.3.1220] - 2026-12-04

### feat: gỡ trình đọc Google Cloud TTS — máy đang chọn Google chuyển sang Siri, dọn sạch cài đặt và từ điển phiên âm riêng của Google

- Anh Bửu 2026-12-04: "giúp tôi gỡ google tts"; duyệt cách hiểu Javis trình lại (máy đang chọn Google ⇒ Siri, xoá sạch dữ liệu Google trên máy như lúc gỡ một TTS tiện ích, CI thôi nhồi key; secret trên GitHub anh tự xoá).
- Gỡ trình đọc `tool == "google"` (REST `readaloud.googleapis.com` + API key): `GoogleTTSService` + `GoogleVoice`, sheet chọn 6 giọng `GoogleVoicePickerList`, `case .google` của `TTSVoiceEngine` / `TTSVoicePreviewPlayer.Request`, dòng "Google Cloud TTS (Online)" của Picker trình đọc, khối "Trạng thái Key hệ thống" + ô API key cá nhân, Stepper số đoạn / độ dài đoạn của Google ở Cài đặt TTS, ô "Google" của popup Lưu ở sheet Thêm từ phiên âm, chip "GGL", tên "Google" ở hub Cài đặt TTS và khối đầu phiên log.
- Gỡ phần chỉ Google có: nạp gộp nhiều đoạn trong một request (`GoogleBatchPrefetch`, `TTSNextChapterPrefixCache+GoogleBatch`, `TTSNextChapterPrefixSynthesizer.googleBatch`, `TTSBatchAudioPayload`), `googlePrefetchCount`, nhánh Google ở `playGoogleTTS` / nạp trước / prefix + chunk 0 chương kế / lượt thử online nền / thử giọng, `googlePitch` trong `TTSPreparedNextChapterKey` và khoá tổng hợp (`TTSSynthesisIdentity` giữ ô số 0 ở chỗ cũ ⇒ khoá của NghiTTS / VieNeu / vtts / tiện ích không đổi), lỗi `GoogleTTSService` trong `RemoteTTSAttemptPolicy`. `TTSManager+RemoteBatchPrefetch.swift` đổi tên `TTSManager+RemotePrefetchDispatch.swift` (chỉ còn dọn task + xếp hàng từng đoạn cho TTS tiện ích).
- `GoogleTTSRetirement` (khuôn `LuatNhanRetirement`, gọi **dòng đầu** `TTSManager.init`, kiểm mỗi lần mở app, chỉ ghi log khi có dọn): `ttsTool == "google"` ⇒ `system` (Siri — cũng là mặc định khi chưa chọn gì); xoá `googleRate` / `googlePitch` / `googleVoice` / `googleChunk` / `googlePrefetchCount` / `googlePrefetchDelay` / `google_cloud_tts_custom_api_key`; có công tắc "Phiên âm tiếng Nhật" / từ điển phiên âm riêng của Google ⇒ `TTSToolDataCleaner.removeAll(forTool: "google")`. Phải chạy trước khi đọc `ttsTool` vì `isExtensionTool` không còn loại `"google"` (giá trị sót sẽ bị coi là TTS tiện ích không có đường dẫn).
- Khôi phục sao lưu cũ: `BackupSettingsArchiver` chặn các khoá trên ở cả hai chiều và đổi `ttsTool` = `"google"` thành Siri; `TTSToolPhoneticDictionary.mergeBackup` bỏ nhánh `google`.
- Giữ nguyên: giọng dự phòng, mục "TTS online" (thử lại + timeout), `RemoteTTSSynthesisCoordinator` — nay chỉ phục vụ TTS tiện ích. Không đụng Google Drive, Gemini / Chế độ AI Google, tìm Google trong trình duyệt / Reader.
- CI: `build-ipa.yml` bỏ `GOOGLE_CLOUD_TTS_API_KEY` ở hai `env`, ở tham số `xcodebuild archive` và khối `plutil` nhồi vào IPA; `project.yml` bỏ khoá Info.plist. Tài liệu: `AGENTS.md`, `.claude/rules/tts.md` (bảng còn 3 đường tổng hợp), `tts-vieneu.md`, `ci-release.md`, `network-dns.md`; `rules.md` chỉ thêm ghi chú "đã gỡ" ở hai mục luật nạp gộp Google (1.3.332 / 1.3.334) và sửa câu Stepper của Google — các bài học cũ giữ nguyên làm lịch sử.
- Chưa build trên macOS (máy Windows) — kiểm bằng CI; chưa thử trên máy.

## [1.3.1219] - 2026-12-04

### fix: AI Anthropic tự gửi lại không kèm temperature khi model mới (Opus 4.7 trở lên, Sonnet 5, Fable…) báo lỗi 400

- Anh Bửu 2026-12-04 gửi log 1.3.1218 (build 1421): `❌ 🤖 [AI] Anthropic Claude lỗi: Lỗi Anthropic API (HTTP 400: … "`temperature` is deprecated for this model.")`. Dòng model Claude mới bỏ tham số lấy mẫu (Opus 4.7 / 4.8 / 5 / 5.5, Sonnet 5, Fable trả 400; Sonnet / Haiku 5.5 từ chối giá trị khác mặc định), mà `AnthropicClient` luôn gửi `temperature` của cấu hình (mặc định 0,3) ⇒ mọi lượt chat AI, quét name, tóm tắt ngữ cảnh, "Kiểm tra kết nối" của provider kiểu Anthropic với các model này đều hỏng.
- Sửa (`AnthropicClient+TemperatureFallback`): `sendChat` đi qua `sendMessages`, `sendChatStreaming` qua `openMessagesStream`. Lỗi HTTP 400 (proxy: 422) mà thân lỗi có chữ "temperature" ⇒ gửi lại **ngay, cùng key** (không tính là lỗi của key, không đổi key), bỏ hẳn khoá `temperature` khỏi JSON (`AnthropicMessageRequest.droppingTemperature`), và nhớ model đó trong phiên app (`temperatureRejectedModels`) ⇒ các lượt sau bỏ tham số từ đầu, mỗi phiên chỉ tốn một lượt hỏng. Lượt gửi lại vẫn lỗi thì báo lỗi như cũ, không vòng lại.
- Không ghi cứng danh sách model: model cũ (Opus 4.6, Haiku 4.5…) và proxy kiểu Anthropic vẫn nhận `temperature`, nên thanh Temperature ở Cấu hình AI giữ nguyên. Không nâng `anthropic-version` (bản `2026-10-21` từ chối `temperature` ở mọi model). `OpenAIClient` không đổi (GPT-5 / dòng o cũng từ chối `temperature` khác 1 nhưng chưa thấy trong log).
- Log `⚠️ [AI] Anthropic model <tên> không nhận temperature (HTTP 400) — gửi lại không kèm tham số này` (một lần mỗi model mỗi phiên, chỉ ghi khi bật log).
- Theo dõi: không còn `temperature`, Opus 5.5 / Sonnet 5.5 mặc định bật suy nghĩ thích ứng, phần suy nghĩ ăn vào `max_tokens: 4096` cố định ⇒ câu trả lời dài (quét name nhiều chương) có thể bị cắt cụt; chưa nâng vì model cũ / proxy giới hạn 4096–8192 sẽ trả 400.
- Dòng `❌ [google_tts - tts] Response.error: JSON Parse error: Unexpected EOF` cùng log là script tiện ích Google TTS gặp phản hồi rỗng (mạng chập chờn), `RemoteTTSAttemptPolicy` vẫn thử lại — không sửa.
- Chưa build (máy Windows); chưa thử trên máy. Thử: Cấu hình AI › provider Anthropic chọn model Opus 4.7 trở lên ⇒ "Kiểm tra kết nối" trả lời được; chat AI trong Reader chạy.

## [1.3.1218] - 2026-12-03

### fix: token <n> đọc 一百二百 thành "100, 200" thay vì cộng dồn ra 300

- Anh Bửu 2026-12-03: câu `挣个一百二百的` qua rule `挣个<n>的` ra "kiếm được 300". `一百二百` là cách nói "một hai trăm" (100 hoặc 200), nhưng `parseSmallChineseNumeral` cộng dồn 一百 + 二百; nhánh liệt kê `enumeratedNumbers` chỉ bắt chữ số trần liền nhau (`一两百`, `三四百`), không bắt hai số trọn vẹn cùng đuôi bậc.
- `QuickTranslationNumberFormatter.repeatedUnitNumbers` (chạy trước `enumeratedNumbers` trong `renderNumeral`): cắt sau mỗi lần gặp chữ bậc cuối chuỗi, được ≥ 2 phần; mỗi hệ số không rỗng, bắt đầu bằng chữ số hoặc `十`, mọi hệ số cùng dãy chữ bậc, không có `零` / `〇` ⇒ liệt kê, nối `, ` như `三四百`. `一百二百` / `一百两百` → 100, 200; `三千四千`, `一万两万`, `十万二十万`, `三千万五千万` tách đúng; phần tự là dạng liệt kê tách tiếp (`三四百五百` → 300, 400, 500).
- Số thật giữ nguyên (soát bằng bản port Python 1-1 của các hàm): `两万万` = 2·10⁸ (hệ số sau rỗng), `一千万一千` = 10001000 (hệ số bắt đầu bằng bậc), `一万一千万` (dãy bậc khác nhau), `三百二十`, `两万四千`, `一万二`, `三百四五十` → 340, 350.
- Sửa thẳng Swift: thư mục tham chiếu `Docs/Plans/token-so-lon/` (`fix.py`, `compare1.py`) không có trong repo / trên máy này nên chưa đo lại trên 6 truyện. Matcher (`isNumber`, chọn độ dài) không đổi — chỉ đổi cách **đọc** cụm đã khớp. Chưa build (máy Windows).

## [1.3.1217] - 2026-12-03

### docs: tách "Lọc name local" khỏi rules/translation.md sang rules/name-filter.md

- Anh Bửu 2026-12-03 chọn ở `/doctor`: ba đoạn "Lọc name local" (danh sách hậu tố / tiền tố / họ / "Không phải name", bộ chữ của luật, bộ lọc LAC + luồng Reader) chiếm ~55k / 88k ký tự của `.claude/rules/translation.md` ⇒ mọi lần sửa code dịch thuật đều nạp thêm ~14k token (ước tính) không liên quan, và file vượt ngưỡng cảnh báo file lớn (~40k ký tự).
- Chuyển nguyên văn sang `.claude/rules/name-filter.md` (`paths`: `Sources/Services/Translation/NameFilter/**`, `Sources/Views/Reader/NameFilter/**`, `Tools/lac-export/**`); `translation.md` còn 32,4k ký tự + một dòng trỏ sang file mới; bảng "Ghi chú theo phân hệ" của `AGENTS.md` thêm dòng `name-filter.md`. Màn lọc name trong Reader (`Sources/Views/Reader/NameFilter/**`) trước không nạp ghi chú nào, nay nạp file mới.
- Không đổi code.

## [1.3.1216] - 2026-12-03

### feat: Gộp vào Từ Điển Chung tự nhập luôn vào VietPhrase, lỗi thì khôi phục bản cũ; tiêu đề cách nút ‹ / ⌄ xa hơn, vùng chạm rộng hơn; sheet Thông báo chỉ còn nấc cao nhất

- Anh Bửu 2026-12-03: "khi bấm gộp từ điển hãy tự động nhập vào vp mới luôn giúp tôi, nhớ có cơ chế rollback nếu lỗi nhé" — duyệt qua `/restate`, chọn bảng hỏi kiểu B (bảng chọn từ đáy màn) ở mockup.
  - Hàng "Gộp vào Từ Điển Chung" (màn Từ điển) hỏi trước: "Gộp N từ chỉnh sửa và M từ đã xoá vào VietPhrase chung. Danh sách từ chỉnh sửa về 0. Lỗi thì tự khôi phục." — "Gộp và nhập vào VietPhrase" / "Huỷ".
  - Gộp xong tự nhập (`DictionaryMergeTask.importMergedResult` ⇒ hàng đợi `GlobalDictionaryEditor.importMergedVietPhrase` ⇒ `DictionaryMergeImporter`, file mới): sao lưu `VietPhrase.dat` + `CustomVietPhrase.txt`, dựng `.dat` vào file tạm (đường cũ xoá file thật trước rồi mới dựng), nạp thử, số từ phải bằng đúng file gộp, thay file thật + xoá lớp sửa đổi, nạp lại và kiểm lần nữa. Bước nào lỗi ⇒ chép lại cả hai bản sao lưu, nạp lại, báo "Nhập lỗi, đã khôi phục VietPhrase cũ: …"; file gộp giữ lại ở màn Thông báo (Nhập vào VietPhrase = thử lại / Xuất file / Bỏ qua).
  - Thanh tiến độ: nửa đầu gộp, nửa sau nhập (dòng chú thích đổi theo bước). Xong ⇒ toast "Đã gộp và nhập N từ vào VietPhrase" ở màn Từ điển; hàng ghi "Đã nhập N từ vào VietPhrase". "Bỏ qua" khoá lúc đang nhập.
  - Bỏ `applyToVietPhrase` / `backUpBaseDictionary`; `refreshFromDisk` không còn đổi trạng thái khi đang chạy.
- Anh Bửu: "sửa lại title cách nút back và nút mũi tên xuống xa hơn một chút, cho vùng bấm nút back và nút xuống rộng hơn".
  - Nút ‹ (`HeaderBackButton`): khung chạm 38 → 44pt, mũi cách tiêu đề ~8 → ~12pt (`titleOverlap` 17 → 19). Nút ⌄ / ✕ trước tiêu đề (`HeaderLeadingIconButton`): khung 36 → 44pt (`HeaderMetrics.leadingIconFrameWidth` mới), cách tiêu đề ~10 → ~14pt (`titleOverlap` 10 → 14). Phần khung thêm nằm dưới tiêu đề (tiêu đề không nhận chạm).
  - Đổi hằng dùng chung ⇒ áp cho mọi chỗ dùng hai nút: trang con trong sheet, trang con của hub, header Reader / truyện tranh / màn nghe (`backFrameWidth` — chỉ rộng vùng chạm), Từ điển, Kiểm tra nguồn / tiện ích, Lọc name local, Tìm trong chương, Trợ lý AI toàn màn, ✕ thoát chọn nhiều của Kệ / Lịch sử lọc.
- Anh Bửu: "sheet thông báo chỉ có nấc cao nhất thôi, bỏ nấc giữa màn hình".
  - Sheet đo trước (`PremeasuredSheetController`) ở trang lớn chỉ còn nấc `.large` (trước giữ cả nấc vừa khít của trang nhỏ ⇒ kéo xuống dừng giữa màn); kéo xuống là đóng. Áp cho mọi trang lớn: Thông báo + kiểm tra nguồn của sheet hub, trang lớn của sheet "+" kiểu hub.
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1215] - 2026-12-03

### feat: màn Thêm / Sửa rule — header chỉ còn tiêu đề và Lưu; thẻ Dịch cùng khuôn thẻ Mẫu, mọi hàng một dòng

- Anh Bửu 2026-12-03 chọn kiểu C ở mockup ("3 nút liên tiếp nhìn hơi xấu", "Chỉnh mockup ô dịch giống ô mẫu", "không được xuống hàng").
- Header: "?" bên trái mở Hướng dẫn viết rule (thay nút sách bên phải), tiêu đề, chữ "Lưu" góc phải (`headerTextButton`, xám khi chưa lưu được; vẫn mở popup lưu như nút cũ). Bỏ thanh Lưu dưới đáy (`DefinitionFooterBar`).
- Thẻ Mẫu: nút ⧉ chép mẫu dời từ header vào hàng đầu thẻ (trước dán / xoá).
- Thẻ Dịch: hàng đầu "Dịch" + "chạm {i} để chèn" + chép / dán / xoá, ô nhập, dải chip `{i}` một hàng kèm trạng thái ngắn ("đã dùng đủ" / "N chưa dùng" / "vượt số token", `QuickTranslationRuleCaptureChipsView(isCompact:)`), vạch ngăn, aa…AA. Chữ phụ một dòng, dài thì cắt "…".
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1214] - 2026-12-03

### feat: bỏ hộp hỏi "Bỏ thay đổi?" — sheet đang sửa dở vuốt xuống / chạm ra ngoài là đóng luôn

- Anh Bửu 2026-12-03: "tôi muốn bỏ đi việc hỏi lại khi đang sửa lở dở mà đóng nữa".
- Gỡ `confirmDiscardOnSwipe` (1.3.641–1.3.1213: sheet có nội dung chưa lưu thì chặn vuốt / chạm ngoài và hỏi "Bỏ thay đổi?") ở cả 12 màn: Thêm / Sửa rule dịch, màn Sửa từ (VP / Name / danh sách chữ Hán), Sửa mục từ điển gốc, trình sửa script tiện ích, Bộ lọc tiện ích, Sửa JSON nguồn Legado, Tạo playlist, Ghi chú của Reader, Token tùy chọn, Bộ ngoặc, Nhân bản giọng VieNeu. Nay đóng thẳng, phần đang sửa dở mất như đã chọn "Bỏ thay đổi".
- Màn Thêm / Sửa rule vẫn xoá bản nháp khi người dùng tự đóng (trước làm trong nút "Bỏ thay đổi"): bộ chặn cũ đổi thành `.onUserDismissSheet { … }` (`SheetUserDismissModifier` + `SheetUserDismissProbe`, delegate trung gian `SheetDismissDelegateProxy` báo `presentationControllerDidDismiss` — chỉ lượt đóng do người dùng, không báo khi màn tự đóng sau khi lưu), không chặn lượt đóng nào nữa. Nhân bản giọng VieNeu vốn dọn mẫu tạm / huỷ lượt lưu dở ở `onDisappear`.
- Bỏ các thuộc tính `isDirty` chỉ còn dùng cho hộp hỏi. Tài liệu: `ui-conventions.md` (mục Header trang & sheet, Sheet cao vừa nội dung).
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1213] - 2026-12-02

### feat: thay thế TTS khớp cụm nhiều từ (có khoảng trắng, dấu ở giữa); thêm từ điển phiên âm chung cho mọi trình đọc — ô "Tất cả trình đọc" ở popup lưu, từ điển riêng vẫn thắng

- Anh Bửu 2026-12-02: "cho thay thế tts áp dụng khoảng rộng hơn thay vì chỉ token … có thể thay thế với nhiều từ, có khoảng trắng, dấu ở giữa", "thêm một từ điển chung khi chọn lưu option tất cả thì lưu vào đó, vẫn ưu tiên từ điển riêng mỗi tts hơn", lý do "thay thế tts đang bị trùng bởi từ điển phiên âm"; duyệt bản diễn đạt, màn từ điển chung đặt "trong nghe truyện (TTS)", có công tắc mặc định bật.
- **Thay thế TTS khớp cụm** (`TTSReplacementPlan`, lượt 0 mới trước hai lượt từ / ký hiệu): mẫu nhiều từ, có khoảng trắng, có dấu câu ở giữa ("Hàn Lập", "Mr. Smith", "Taj,") thay cả chuỗi khi các từ / dấu liên tiếp trùng mẫu — không phân biệt hoa thường, nhiều khoảng trắng coi như một, chỉ khớp trọn từ ("Kamar" vẫn không khớp trong "Kamar-Taj"), cụm dài hơn thắng, chữ vừa thay không bị luật khác thay tiếp. Luật một từ / một ký hiệu giữ như cũ. Kiểm tra mẫu (`TTSReplacementRuleValidator`) bỏ lỗi "Không phải 1 token", chỉ còn lỗi mẫu rỗng / có khoảng trắng đầu-cuối; dòng xanh mô tả "Luật cụm". `matchKey` gộp khoảng trắng ⇒ "Hàn  Lập" và "Hàn Lập" là một mẫu.
- **Từ điển phiên âm chung** (nhánh `*` của `TTSToolPhoneticDictionary`): áp cho NghiTTS, VieNeu, vtts, Siri, Google và mọi TTS tiện ích; khớp mọi từ, giữ dấu; từ nào từ điển riêng của trình đọc có mục thì dùng mục riêng. Cài đặt › Nghe truyện (TTS) › Chung có hai hàng mới: "Từ điển phiên âm chung ›" (tìm, thêm, sửa, xoá, nhập, xuất) và công tắc "Áp dụng từ điển phiên âm chung" (mặc định bật). Popup "Lưu từ phiên âm" có ô **"Tất cả trình đọc"** đầu danh sách; chip gợi ý badge "CHG". Có trong Sao lưu (cùng file).
- Tài liệu: `tts.md` (luật cụm, từ điển chung).
- Sửa lỗi biên dịch CI của 1.3.1212: `TTSPhoneticSuggestionBuilder.suggestions` là `public` mà tham số `toolHits` dùng kiểu `internal` ⇒ hạ hàm về `internal` (mọi chỗ gọi trong app).
- Chưa build (máy Windows), chưa thử trên máy. Luật thay thế một từ cũ không tự chuyển sang từ điển chung. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1212] - 2026-12-02

### feat: chip gợi ý từ điển Siri / Google / tiện ích ở màn Thêm từ; bỏ ô "Gốc" (sheet Copy gốc) và ô "Đọc" của menu bôi đen; nhãn "Từ gốc" không xuống dòng

- Anh Bửu 2026-12-02: "thêm chip gợi ý từ điển Siri/Google/tiện ích vào màn Thêm từ", "bỏ bôi đen mở sheet copy từ gốc, xoá sheet copy gốc luôn, xoá, bôi đen đọc luôn", "sheet thêm từ mới, chữ từ gốc bị xuống hàng, đừng cho nó xuống hàng".
- **Chip gợi ý** của màn Thêm từ (và Sửa từ) có thêm một chip cho mỗi trình đọc Siri / Google / TTS tiện ích có mục cho từ gốc: badge "SIR" / "GGL" / ba chữ đầu tên tiện ích, VoiceOver đọc tên trình đọc; nhấn giữ ⇒ "Xoá khỏi từ điển <trình đọc>" như chip NGI / VIE / VTT (`TTSPhoneticSuggestion.Origin.toolLibrary` + `tool` / `toolName` / `toolBadge`, `TTSToolPhoneticDictionary.hits(for:)`).
- **Menu bôi đen của Reader**: bỏ ô "Gốc" và xoá hẳn sheet Copy nội dung gốc (`ReaderCopyOriginalOverlayView`, `openCopyOriginalPanel`, `commitCopyOriginal`, cờ `showingCopyOriginalSheet`); bỏ ô "Đọc" (đọc nhanh chữ bôi đen bằng Google / Siri — `readSelectedText`). Lưới còn 2 hàng × 4: Phiên âm · Copy · Ghi chú · Dấu trang / Dịch · Thay thế · Tìm · Xoá, cột "Nghe" giữ nguyên; bong bóng hẹp lại 327 → 275pt. Ô "Copy" (chép chữ đang hiện) vẫn còn.
- **Nhãn đầu hàng không xuống dòng** (`definitionRowLabel()`): một dòng, nhãn dài hơn 36pt ("Từ gốc") giãn theo chữ — áp cho mọi màn kiểu panel Dịch.
- Tài liệu: `ui-conventions.md` (mục mới "Menu bôi đen của Reader", bỏ Copy gốc khỏi danh sách panel), `tts.md`, `reader-text-pipeline.md`.
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1211] - 2026-12-02

### feat: từ điển phiên âm riêng cho Siri / Google / từng TTS tiện ích, popup lưu phiên âm chọn nhiều, NghiTTS / VieNeu khớp giữ dấu, gỡ TTS tiện ích xoá sạch dữ liệu của nó

- Anh Bửu 2026-12-02: "thêm từ điển phiên âm cho riêng mỗi tts (kiểu giống vieneutts, vtts, nghitts), các ext tts nếu bị gỡ đi thì hãy [xoá] tất cả dữ liệu lưu quan đến nó (bao gồm config, từ điển phiên âm,...)", "popup lưu phiên âm, cho chọn nhiều option"; duyệt bản diễn đạt, chọn khớp "mọi từ, giữ dấu", "Đổi cả ba sang giữ dấu", ô tích sẵn "Trình đọc đang dùng".
- **Từ điển phiên âm riêng của Siri, Google và mỗi TTS tiện ích** (`TTSToolPhoneticDictionary`, file `FreeBook/TTS/phien-am-trinh-doc.plist` theo trình đọc): khớp cả từ, giữ dấu (như vtts), áp ở tầng service trước "Phiên âm tiếng Nhật" — mục người dùng đi nguyên văn. Cài đặt TTS › "Quản lý riêng của trình đọc" có hai hàng mới khi trình đọc là Siri / Google / tiện ích: "Từ điển phiên âm ›" (màn `TTSToolPhoneticDictionaryView`: tìm, thêm, sửa, xoá, nhập 3 cách, xuất .plist / .json, xoá tất cả) và công tắc "Áp dụng từ điển phiên âm" (mặc định bật). Có trong Sao lưu / Khôi phục (gộp theo trình đọc).
- **Popup "Lưu từ phiên âm" chọn nhiều**: ô vuông cho NghiTTS, VieNeu-TTS, vtts, Siri, Google và từng TTS tiện ích đã cài; "Chọn hết / Bỏ chọn hết"; bỏ mục "Tất cả"; không tích gì ⇒ nút Lưu mờ; quá 6 hàng thì cuộn trong thẻ. Ô tích sẵn = từ điển của màn đang mở, mở từ Reader ⇒ trình đọc đang chọn ở Cài đặt TTS (trước luôn NghiTTS). Toast ghi đúng các từ điển đã ghi được. `PhoneticDictionaryWriter` nhận tập đích (`Target`) thay enum `Destination`.
- **NghiTTS và VieNeu khớp giữ dấu tiếng Việt** (`PhoneticDictionaryKey`: NFC, chỉ gấp `ā ī ū ē ō`, chữ thường — lưu và tra cùng một hàm): mục "ban" không còn đọc thay "bàn" / "bán"; mục NghiTTS có dấu ("mangekyō") nay khớp (trước lưu có dấu mà tra bằng khoá gấp dấu nên không bao giờ khớp). Mục VieNeu cũ đã bị gấp dấu lúc lưu ("hà" thành "ha") chỉ còn khớp chữ không dấu — không chuyển đổi được.
- **Gỡ TTS tiện ích xoá sạch**: ngoài thư mục, cấu hình, ghim, `localStorage` như cũ, nay xoá cả giọng, tốc độ, cao độ, độ dài đoạn, tải trước, công tắc "Phiên âm tiếng Nhật", công tắc + từ điển phiên âm riêng (`TTSToolDataCleaner`, gọi trong `ExtensionTransactionCoordinator.uninstallExtension` — mọi lối gỡ). Câu xác nhận gỡ ghi rõ.
- Tài liệu: `tts.md` (đoạn mới "Từ điển phiên âm — mỗi trình đọc một bộ, khớp giữ dấu"), `ui-conventions.md` (popup chọn nhiều).
- Chưa build (máy Windows), chưa thử trên máy. Chip gợi ý ở màn Thêm từ vẫn chỉ tra ba từ điển offline. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1210] - 2026-12-02

### feat: màn Thêm / Sửa phiên âm, Thêm thay thế TTS, Thêm / Sửa rule dịch, panel Xoá từ rác và Copy gốc theo khuôn thẻ panel Dịch — Lưu mở popup chọn nơi lưu; nút Lưu cỡ thường canh mép trên

- Anh Bửu 2026-12-02 duyệt mockup https://claude.ai/artifact/BbQo8UaMetKkmf6Thyb3o2 ("Thêm vẽ lại màn edit", "mình vẫn muốn kiểu bấm lưu sẽ hiện option lưu hơn", "hiển thị kiểu popup như nhập file đi", "Duyệt, code đi") và https://claude.ai/artifact/VpsBse6b3q14qwLQRozuDo cho Xoá từ rác + Copy gốc ("duyệt"); rồi "nút lưu ở màn dịch nhỏ quá, cứ để to như thường, chỉ cần phần cạnh trên bằng với NE/VP R/C được rồi — sửa đồng bộ cho các sheet khác".
- **Popup chọn nơi lưu** `SaveChoicePopup` + `.saveChoicePopup(…)` (`Views/Common/SaveChoicePopup/`, mới): cùng cơ chế popup nhập file — giữa màn, radio + mô tả, nút "Lưu", chạm ngoài là huỷ, `onConfirm` chạy sau khi popup đóng hẳn; lựa chọn không dùng được thì mờ.
- **Mảnh dùng chung** (`Views/Common/DefinitionPanel/`): `DefinitionTextCard` (ô 2 dòng, dán / xoá luôn có mặt), `DefinitionStatusLine` (dòng trạng thái giữ chỗ), `DefinitionFooterBar` (hàng cuối + nút đặc), `DefinitionCopyButton` (⧉ ở header, panel Dịch dùng lại), `SelectionSentenceCard` (thẻ câu gốc + token của hai panel bôi đen).
- **Nút Lưu / Cập nhật cỡ thường, canh mép trên** (panel Dịch Reader + truyện tranh, màn Sửa từ, mọi màn mới ở dưới): cao 44 ôm chữ, mép trên bằng mép trên cụm NE|VP|PN · R|C, phần dư thò xuống — thay nút gọn 32 của 1.3.1207 (`AppFilledButtonStyle.isCompact` bỏ).
- **Thêm từ phiên âm** (`AddWordSheet`): thẻ "Từ gốc", thẻ phiên âm 2 dòng, hàng "Gợi ý" cao cố định, dòng trạng thái (lỗi khoá đỏ / nhắc / "Đọc X thành …"), ⧉ chép từ gốc; "Lưu" ở hàng cuối ⇒ popup NghiTTS / VieNeu-TTS / vtts / Tất cả, chọn sẵn từ điển của màn gọi (thay `Menu` 4 mục ở header). Chip gợi ý + nhấn giữ xoá tách sang `AddWordSheet+Suggestions` (file chính vượt 400 dòng).
- **Sửa từ phiên âm** (`EditWordSheet`): cùng khung, thẻ "Từ gốc" chỉ đọc, "Lưu" ở hàng cuối lưu thẳng (một nơi lưu). `TTSReplacementSuggestionSection` có kiểu `.labeledRow` thay `.singleRow`.
- **Thêm thay thế TTS** (Reader, `AddTTSReplacementSheet`): bỏ `Form` 4 section ⇒ thẻ "Gốc" (viền đỏ khi mẫu sai), thẻ "Đọc thành" 2 dòng + công tắc "Kích hoạt thay thế", hàng "Gợi ý", dòng trạng thái (lỗi / cảnh báo đầu tiên của `TTSReplacementRuleValidator`, hết lỗi thì tóm tắt); "Lưu" ⇒ popup Riêng truyện này / Chung. Nay là **sheet đo trước** (`.glassPremeasuredSheet`, trước `.fittedSheet` 500).
- **Thêm / Sửa rule dịch** (`QuickTranslationRuleEditorSheet`, vẫn toàn màn): `Form` ⇒ `ScrollView` các thẻ (`+Cards`): thẻ "Mẫu" (dòng / bộ khi sửa, dán / xoá, ô nhập, dải chip token, bảng token, **ô giữ chỗ cao cố định** cho thanh min–max của token đang chọn — chạm token không đẩy thẻ dưới), thẻ "Dịch" (ô nhập, hàng "Chèn" `{i}`, aa…AA), thẻ Kiểm tra **2 dòng cố định** (lỗi lưu > lỗi cú pháp > cảnh báo, thừa "+N"); header ⧉ chép mẫu + 📖 Hướng dẫn. "Lưu" ⇒ popup ba bộ (riêng truyện / tên chương / chung — thêm không có truyện thì "riêng" mờ; trước đó chạm Lưu lưu thẳng), sửa mà đổi mẫu ⇒ popup Thay rule cũ / Lưu thêm rule mới, sửa không đổi mẫu ⇒ lưu thẳng. Bảng token **giữ xuống dòng** (mockup vẽ một hàng cho gọn; 1.3.339 bỏ cuộn ngang vì token bị khuất). `QuickTranslationRuleDraftIssuesView` bỏ.
- **Panel Xoá từ rác**: header + ⧉, thẻ câu gốc + token như Dịch (chữ khớp mẫu **gạch đỏ** ngay trong câu), thẻ "Mẫu xoá" (dán / xoá + hàng "Còn lại" = câu sau khi xoá + "N chỗ khớp"), dòng trạng thái, nút "Xoá" đỏ; bỏ phụ đề và nút "Huỷ" (vuốt xuống / chạm ngoài là đóng).
- **Panel Copy gốc**: thẻ câu gốc + token, thẻ xem trước (chữ sẽ copy 2 dòng chữ to + hàng "Dịch" của cụm + số ký tự), dòng nhắc "Vuốt xuống / chạm ra ngoài cũng copy đúng cụm này", nút "Copy"; mọi đường đóng vẫn copy như cũ. Hai panel bỏ lề ngang riêng (nơi trình bày đã đệm 16 — trước cộng đôi).
- Tài liệu: `ui-conventions.md` (mục mới "Màn thêm / sửa khác theo khuôn panel Dịch", panel Dịch), `tts.md`, `translation.md`.
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1209] - 2026-12-02

### perf: mọi sheet không mở toàn màn theo luật nhớ chiều cao — lần đầu cao cố định tính theo phần tử, lần sau mở đúng chiều cao đã đo

- Anh Bửu 2026-12-02: "sửa luôn tất cả sheet chưa sửa theo kiểu cố định lần đầu mở và đo chiều cao lưu lại, lần sau mở thẳng theo chiều cao", chọn "Em tính theo phần tử" cho lần đầu, rồi "Phần chiều cao chỉ làm các sheet không hiển thị full màn hình thôi nhé".
- Bỏ `.presentationDetents` nấc cứng, gắn `.fittedSheet(<tên>, fallbackHeight: <cộng phần tử>)` (phép cộng ghi ở comment từng chỗ) cho: Hẹn giờ tắt phim / nhạc (0,64 ⇒ 535), Dịch phụ đề / Dịch lời (nửa ⇒ 770), Tra từ điển trình duyệt (nửa ⇒ 440), Kiểu hiển thị danh sách (nửa ⇒ 450; bản gọn 268 ⇒ 218 / 250, đo `.content`), Bản cập nhật mới (490), Có gì mới (344), Nhập kho tiện ích (235), Chọn script của tiện ích (650), Thêm / Sửa công cụ tra cứu (260 ⇒ 235), Thêm / Sửa từ lọc rác (320), Thêm / Sửa quy tắc TOC (340 ⇒ 320), Thử rule (0,6 ⇒ 290), Thêm / Sửa quy tắc thay thế TTS (nửa ⇒ 380), Hẹn giờ · mục lục TTS (0,88 ⇒ 710), Thêm thay thế TTS (nửa ⇒ 500), Cài đặt trình đọc (0,75 ⇒ 610, bật dịch 720 — chuyển từ chỗ mở `ReaderView` vào `ReaderSettingsView`), Cài đặt dịch truyện tranh (nửa ⇒ 390 / 560), Nhập truyện · Chọn cấu trúc (nửa ⇒ 470), Tất cả tập phim (nửa ⇒ theo số hàng / số tập), dòng báo tải nhiều tập (0,2 ⇒ 120). Khoá theo trạng thái lúc mở ở chỗ nội dung khác nhau (bật / tắt dịch, scope, số tập).
- **Giữ như cũ**: sheet mở toàn màn (Cài đặt tiện ích, Cài đặt trình duyệt, Lịch sử trình duyệt, AI, Sửa rule, Thông báo…), bảng chia sẻ / chọn file, trình duyệt / đăng nhập web, trình sửa script / JSON, mục lục Reader / truyện tranh (0,88), bốn panel bôi đen; danh sách dài hơn màn (Chọn bảng mã, Chọn quy tắc TOC, Tất cả tập của phim > 12 hàng / 16 tập) giữ nửa màn — `.fittedSheet` nhớ số đo dài hơn màn thì lần sau toàn màn mãi.
- Ba agent làm song song theo ba nhóm thư mục, phiên chính đọc lại diff. Tài liệu: `ui-conventions.md`.
- Chưa build (máy Windows), chưa thử trên máy. Hẹn giờ · mục lục TTS là `TabView` kiểu trang — đầu dò có thể đo khung trang (số nhớ = chiều cao đang hiện). `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1208] - 2026-12-02

### feat: dòng nghĩa rule của panel Dịch gọn — nghĩa rule đầu dòng, ô phạm vi R / C / T + trạng thái ngắn cuối dòng

- Anh Bửu 2026-12-02: "mockup lại hàng hiện nghĩa của rule cho gọn", chọn **kiểu A** ở mockup https://claude.ai/artifact/82tQJqqezsjdkgkodFJ3mW (so với bản hiện tại, kiểu B nhãn đầu dòng, kiểu C chỉ chữ).
- Thẻ Rule (`ReaderDefinitionOverlayView+Rules`, dùng chung Reader + truyện tranh): dòng dưới chip giờ là chữ rule sinh ra ở đầu dòng (cuộn ngang, bôi chọn được; rule thua ⇒ chữ mờ, rule tắt ⇒ gạch ngang), cuối dòng ô vuông phạm vi **R** riêng (đỏ) · **C** chung (xám) · **T** tên chương (tím) + trạng thái ngắn "áp dụng" (màu nhấn) / "thua #N" (cam) / "tắt" (xám) / "token tắt" / "quá phức tạp". Bỏ chuỗi đầu dòng "dòng 496 · chung · đang áp dụng" — số dòng đã có trên chip "#496". Trợ năng đọc đủ "nghĩa rule, bộ, trạng thái".
- `ReaderRuleChipStyle` thêm `scopeLetter` / `scopeColor` / `shortLabel` / `statusColor`.
- Tài liệu: `ui-conventions.md` (mục "Panel Dịch & màn Sửa từ").
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1207] - 2026-12-02

### fix: nút Lưu / Cập nhật của panel Dịch và màn Sửa từ gọn, cao bằng cụm NE|VP|PN · R|C

- Anh Bửu 2026-12-02: "nút lưu phình quá so với nút ne/vp r/c nhìn khá khó chịu".
- `AppFilledButtonStyle` thêm `isCompact` (mặc định `false` — mọi nút đặc khác giữ nguyên): cao 32, chữ 14pt nửa đậm, lề ngang 12. Hàng cuối của panel Dịch (`ReaderDefinitionOverlayView+Rows`) và màn Sửa từ / Thêm từ (`DictEntryEditSheet+Layout`) dùng `AppFilledButtonStyle(fullWidth: false, cornerRadius: 8, isCompact: true)` (trước cao 44, chữ 17, bo 10); hàng cuối cao 44 ⇒ 36.
- Tài liệu: `ui-conventions.md` (mục "Panel Dịch & màn Sửa từ").
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1206] - 2026-12-02

### fix: panel Dịch bớt lề, badge màn Thêm / Sửa từ không còn thành "…", Quản lý nghĩa từ cao vừa nội dung

- Anh Bửu 2026-12-02 (ảnh máy bản 1.3.1205): "Màn dịch padding lớn quá", "Màn quản lý nghĩa phần dưới dư quá nhiều", "Thêm tiền tố hậu tố có dấu ... gì rất lạ".
- **Panel Dịch** (`ReaderDefinitionOverlayView`): bỏ lề ngang 20 của riêng panel — nơi trình bày (Reader, truyện tranh) đã đệm 16, cộng lại thành 36 mỗi bên; khoảng trên 25 ⇒ 14 (chỉ chừa thanh kéo), bỏ lề dưới 8 thừa.
- **Badge ở header màn Sửa từ / Thêm từ** (`DictEntryEditSheet+Rows`): 1.3.1205 đặt `layoutPriority(-1)` để badge co trước khi chật, nhưng `Spacer` của `GlassSheetTitleBar` (ưu tiên 0) lấy hết chỗ trước ⇒ badge chỉ còn "…" kể cả khi đủ chỗ. Bỏ ưu tiên âm; tiêu đề `GlassSheetTitleBar` ưu tiên 1 để khi thật sự chật thì badge cắt đuôi, tiêu đề giữ đủ.
- **Quản lý nghĩa từ** (`ManageDefinitionsView`): `.fittedSheet("Quản lý nghĩa từ", fallbackHeight: 480)` — trước mở toàn màn, dư mảng lớn dưới thẻ. Lần đầu 480 (tiêu đề 56 · chữ + Hán Việt 34 · 5 nhóm × 56 · dòng trạng thái 18 · khoảng cách 28 · lề 28 · vạch home 34), từ lần sau số đã đo; kéo lên toàn màn được.
- Tài liệu: `ui-conventions.md`.
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1205] - 2026-12-02

### feat: panel Dịch và màn Sửa từ / Thêm từ bố cục thẻ cao cố định — Tra ở góc trên, nút chép chữ gốc, chip rule "#dòng", Lưu cùng hàng nơi lưu

- Anh Bửu 2026-12-02: "thiết kế lại màn hình dịch của reader cho gọn gàng và đẹp hơn", "cần cố định đủ thành phần … ô nhập nghĩa cần có 2 hàng", "cần sửa các màn edit khác học theo màn dịch này", "Tôi muốn thêm 1 nút copy từ gốc đã chọn", "hiển thị dòng thứ mấy của mỗi chip rule trên dịch gọn hơn" (chọn "#12 nhỏ"); duyệt mockup https://claude.ai/artifact/UfYyo4ohGyp4dYYSQxNewb.
- **Panel Dịch** (`ReaderDefinitionOverlayView` + `+Rows` + `+Rules`, dùng chung Reader + truyện tranh) — 6 khối cao cố định: header "Dịch" + ⧉ chép chữ gốc đang chọn + "🔍 Tra ⌄" (menu công cụ tra cứu + "Sửa danh sách", thay dải nút tra cứu cuối panel) · thẻ câu gốc (viên ‹ › hai đầu) + token · thẻ ô nghĩa 2 dòng (dán / xoá luôn có mặt, vòng xoay thay nút xoá khi đang tra) + aa…AA và ⚙ Quản lý nghĩa · hàng "Nghĩa" + chip · thẻ Rule (chip một dòng `#dòng mẫu` + "+ Rule"; dòng nghĩa rule "dòng N · bộ · trạng thái" + chữ rule) · hàng cuối NE|VP|PN, R|C, nút **Lưu** ôm chữ (trước là nút "Cập nhật" rộng một hàng). Chip đang chọn / nút loại đang chọn theo màu nhấn.
- **Màn Sửa từ / Thêm từ** (`DictEntryEditSheet`, `+Layout` mới, `+Rows`) cùng khung: Tra + ⧉ ở header cạnh badge và bút chì (badge co trước khi hàng chật); bút chì gõ lại chữ gốc **ngay tại hàng chữ gốc** (Return ⇒ về hàng chữ) thay vì chèn ô; thẻ ô nghĩa + aa…AA (+ Nhật | Anh ở chế độ từ điển, ⚙); hàng chip "Nghĩa"; **dòng trạng thái giữ chỗ** — một câu, lỗi đỏ > cảnh báo ghi đè cam > thông tin xám (trước mỗi câu một dòng chèn thêm); hàng cuối R | C của danh sách (trước ở cuối hàng aa…AA) + nút "Cập nhật" / "Thêm".
- Mảnh dùng chung mới ở `Views/Common/DefinitionPanel/`: `DefinitionHeaderActions` (⧉ qua `ClipboardCopier`, toast "Đã chép …"; menu Tra), `SelectionChevronPill`, `.definitionCard()`, `.definitionRowLabel()`. `ReaderRuleTraceChip` gọn một dòng (phạm vi + trạng thái đọc ở dòng nghĩa rule).
- Không đổi luật lưu / tra / rule. Tài liệu: `ui-conventions.md` (mục mới "Panel Dịch & màn Sửa từ — bố cục thẻ", sửa mục "Danh sách vế trái chữ Hán").
- Chưa build (máy Windows), chưa thử trên máy — nhất là chiều cao thật của các khối, menu Tra trong sheet, chỗ badge dài ở header Sửa từ trên máy 375 pt. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1204] - 2026-12-02

### fix: header màn duyệt Lọc name local không còn trong suốt sau khi đóng sheet con của màn Sửa từ; log chuỗi màn khi sheet chồng sheet

- Anh Bửu 2026-12-02: "mở quản lý tiền tố hậu tố rồi đóng đi thì header duyệt tên riêng bị trong suốt dẫn đến title và icon bị đè lên header của reader" — bị ngay lúc đóng màn Quản lý (màn Sửa từ còn mở), cả với màn Thêm / Sửa của hàng Tiền / Hậu; duyệt bản diễn giải, gửi log phiên 1.3.1202 (đúng chuỗi Sửa từ ⇒ Quản lý ⇒ đóng, không dòng lỗi — đầu dò header chỉ ghi lúc màn hiện ra nên không bắt được lúc hỏng).
- **`LocalNameFilterSheet`** (màn toàn màn chứa màn duyệt) tự vẽ nền đặc `systemBackground` phủ cả vùng an toàn: sheet chồng sheet trên màn này để lộ Reader phía sau qua vùng header (thanh điều hướng iOS 26 không có nền) — có nền đặc thì không gì lộ ra. Nguyên nhân phía UIKit **chưa xác nhận**.
- **Log chẩn đoán `🧭 [PresentChain]`** (`PresentationChainProbe`, file mới ở `Views/Common/FittedSheet/`): sheet đo trước mở từ màn đã được trình bày ⇒ ghi chuỗi màn từ gốc cửa sổ lúc mở xong, đóng xong / vuốt đóng (và lại sau 0,4 s): tên type · kiểu trình bày · có trong cửa sổ không · khung thật trong cửa sổ · độ mờ nền / alpha. Chỉ khi bật Ghi log.
- Tài liệu: `ui-conventions.md` (mục "Màn toàn màn thay sheet").
- Chưa build (máy Windows), chưa thử trên máy. Còn bị thì xin anh log phiên có bật Ghi log (dòng `🧭`). `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1203] - 2026-12-02

### fix: Thêm / Sửa từ màn Quản lý tiền tố, hậu tố phủ lên — màn Quản lý đứng yên, không đóng rồi chạy lên lại

- Anh Bửu 2026-12-02: "mở thêm tiền tố hậu tố từ quản lý tiền tố hậu tố rồi đóng sẽ có hiệu ứng quản lý tiền tố hậu tố chạy lên lại khá khó chịu. Hãy làm nó đứng nguyên đó, chỉ là bị che bởi sheet mới như sửa từ ấy, chứ đừng đóng lại … Nhớ rule thiết kế này"; duyệt bản diễn giải.
- **Màn Quản lý tiền tố, hậu tố** (`LocalNameFilterAffixManagerView`) tự trình bày màn Thêm / Sửa (`LocalNameFilterAffixManagerEditor`) bằng `.glassPremeasuredSheet` ở gốc màn — sheet đo trước, UIKit trình bày **chồng** lên, màn Quản lý đứng yên phía dưới; đóng màn Thêm / Sửa (lưu hay vuốt) ⇒ màn Quản lý đọc lại danh sách. Bỏ chuỗi 1.3.1176 (đóng màn Quản lý ⇒ mở Thêm / Sửa ở lớp hai ⇒ đóng thì mở lại màn Quản lý): `LocalNameFilterReviewAffixRows` chỉ còn mở / đóng màn Quản lý (bỏ `pendingEdit`, `managerEdit`, `.sheet` thứ hai, tham số `onEdit`). Lỗi "hiện rồi tự đóng" mà chuỗi cũ né là của `.sheet` SwiftUI lồng; sheet đo trước là `UIHostingController` riêng nên không dính.
- **Hai luật thiết kế** ghi vào `ui-conventions.md` (mục mới "Luật thiết kế màn / sheet" + đoạn "Sheet con phủ lên, sheet cha đứng yên" thay luật "Không trình bày sheet lớp ba"): (1) mọi thành phần luôn có mặt, chiều cao cố định — không xổ ra / chèn thêm; (2) không đóng sheet cha để mở sheet con. Sửa ghi chú màn Quản lý ở `translation.md`, comment `DictEntryEditChildSheet`.
- Chưa build (máy Windows), chưa thử trên máy — nhất là chồng ba lớp (Sửa từ ⇒ Quản lý ⇒ Thêm / Sửa) với bàn phím. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1202] - 2026-12-02

### perf: chiều cao lần đầu tính riêng cho từng sheet (Dịch QT 400, Bộ lọc 320, Thứ tự rule 230); panel bôi đen về như cũ — khớp theo nội dung

- Anh Bửu 2026-12-02: "nên tính toán kỹ 'Khoảng vừa' cho từng màn sheet, dùng giữa màn hình là quá ẩu", "ý tôi là claude tự tính xem với chừng đó phần tử trong sheet thì cho con số cố định ban đầu mỗi sheet bao nhiêu", rồi "panel Dịch, Copy gốc … đang đặt rất ổn rồi (bản cũ)"; duyệt bản chốt.
- **Chiều cao lần đầu cố định, tính theo phần tử** (`.fittedSheet(_:fallbackHeight:)` — mới; luật 1.3.1201 giữ: từ lần sau số đã nhớ, không đổi nấc khi đang mở): Dịch QT trình duyệt **400** (tiêu đề 56 · "Bản gốc" 2 dòng 91 · "Bản dịch" 3 dòng 131 · hàng nút 36 · khoảng cách 28 · lề dưới 24 · vạch home 34); Bộ lọc tiện ích **320** cho lần đầu của mỗi tab (tiêu đề 56 · khung nhóm 35 · ~3 mục lọc × 60 · vạch home 34); Thứ tự ưu tiên rule **230** khi mở lúc truyện chưa "Đặt riêng" (tiêu đề 56 · nhóm 40 · hàng công tắc 44 · vạch home 34), đã đặt riêng ⇒ toàn màn (danh sách tiêu chí dài) — nhớ riêng theo hai trạng thái.
- **Panel Dịch / Xoá từ rác / Copy gốc của Reader + panel Dịch truyện tranh về đúng như trước 1.3.1201**: `FittedSheetSizer` có thêm **chế độ theo nội dung** (`followsContent`, luật cũ giữ nguyên văn — mở ở số đã nhớ, mở xong khớp theo nội dung cả hai chiều, co giãn mượt, giữ nấc lúc bàn phím / sheet con rồi áp sau); chỉ 4 panel này dùng.
- Tài liệu: `ui-conventions.md` (mục "Sheet cao vừa nội dung").
- Chưa build (máy Windows), chưa thử trên máy. Máy đã mở các sheet này trước đây ⇒ đã có số nhớ, con số mới chỉ thấy ở lần đầu trên máy mới / tab Bộ lọc chưa mở bao giờ. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1201] - 2026-12-02

### perf: sheet cao vừa nội dung không bao giờ đổi chiều cao khi đang mở — lần đầu nấc cố định, đo rồi nhớ cho lần sau

- Anh Bửu 2026-12-02: "lần đầu hiển thị sheet hãy để nó hiển thị cố định một khoảng vừa, sau đó đo và lưu lại chiều cao cần thiết (tuyệt đối không điều chỉnh chiều cao lần đầu để khỏi giật), lần thứ 2 trở đi thì dùng chiều cao đã lưu"; duyệt bản diễn đạt, chọn "giữ nguyên cao" cả khi nội dung đổi do thao tác lúc đang mở, và **bỏ đợt 4** (đo trước panel bôi đen).
- **Luật mới của `FittedSheetSizer`** (bộ `.fittedSheet` chung): nấc lúc mở = chiều cao đã nhớ của sheet (`SheetHeightMemory`, qua các lần mở app); chưa nhớ ⇒ nấc cố định (`fallbackDetent` — thường nửa màn; Thứ tự ưu tiên rule toàn màn). Số đo sau khi trình bày xong **chỉ ghi nhớ cho lần mở sau** (log `📐 [FitSheet] <tên>: Nhớ cho lần mở sau: A ⇒ B (đang hiện C, giữ nguyên)`), **không** đổi nấc đang hiện — kể cả lần đầu, kể cả khi nội dung đổi; số đo lúc bàn phím hiện không ghi. Người dùng vẫn tự kéo lên toàn màn được. Bỏ luật cũ "theo nội dung cả hai chiều, co giãn mượt sau khi mở" (1.3.1169–1191) và bước "giữ nấc chờ sheet con đóng rồi áp".
- Áp cho các sheet còn dùng `.fittedSheet`: 4 panel bôi đen (Dịch / Xoá từ rác / Copy gốc của Reader, Dịch truyện tranh), Dịch QT của trình duyệt, Bộ lọc tiện ích (nhớ theo từng tab), Thứ tự ưu tiên rule, và đường lùi `.sheet` của các sheet đo trước. Sheet **đo trước** (hub, đĩa nghe, "+", Tuỳ chọn truyện, Sửa từ, playlist, bộ sưu tập, các sheet có ô nhập…) giữ nguyên — đã đúng chiều cao ngay lần đầu.
- Tài liệu: `ui-conventions.md` (mục "Sheet cao vừa nội dung": luật mới, đợt 4 bỏ).
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1200] - 2026-12-02

### perf: màn Sửa từ / Thêm từ đo nội dung trước khi mở ở mọi chỗ — trượt lên đúng chiều cao ngay lần đầu

- Anh Bửu 2026-12-02: "tiếp tục đợt 3, làm màn Sửa từ" (đợt 3 của kế hoạch 4 đợt; anh đã gạt cách "tra xong rồi mới mở" — "làm vậy chậm lắm").
- **Khảo sát**: các hàng nạp sau khi mở của `DictEntryEditSheet` (dải token, ô nghĩa, dải chip nghĩa) **vốn đã cao cố định** (32 / 52–56 / 36) ⇒ không cần thêm hàng giữ chỗ. Màn vẫn co / giãn lúc mở vì `FittedSheetSizer` nhớ **một** chiều cao cho cả một kiểu màn (`Sửa từ|list|…|new/source/edit`) trong khi hàng phụ (lọc name), phần riêng của từng danh sách, dòng báo khác nhau theo màn.
- **Màn Sửa từ** (`DictEntryEditSheet`): bỏ `NavigationStack` (chiếm hết khung, không đo trước được) — tiêu đề "Sửa từ" / "Thêm từ" + badge + bút chì ở `GlassSheetTitleBar`; bỏ hai bộ đo chiều cao (`GeometryReader` + `PreferenceKey`) và nấc vừa khít riêng; `+FittedDetent` chỉ còn `PresentationChrome`: sheet đo trước ⇒ gắn đầu dò (`FittedSheetOpeningProbe` — bộ giữ focus ô nghĩa vẫn biết sheet con phủ lên / sheet đang đóng / mở xong để focus ô chữ gốc của màn Thêm), đường `.sheet` cũ ⇒ nửa màn + lớn. Đóng sau khi lưu: `premeasuredSheetActions.close(fallback: dismiss)` (mới — gọn cho view mở được cả hai đường).
- **Mọi chỗ mở** đổi sang `.glassPremeasuredSheet`: danh sách VP / Name riêng + chung (`DictionaryListView`, `GlobalBaseDictionaryListView` — cả "Thêm từ mới" nhiều dòng của `DictEntrySheet`, nay `VStack` + ô nhập cao 180), Pronouns / Phiên âm (`BaseDictionaryListView` — "Sửa mục"), màn duyệt tên riêng AI / Lọc name local (`ReaderAINameReviewSheet`), Hậu tố / Tiền tố, Không phải name, Bộ chữ của luật, token tùy chọn, Danh sách họ. Sheet con của màn Sửa từ (`DictEntryEditChildSheet.Host` — Thêm / Sửa tiền tố, hậu tố từ hàng Tiền / Hậu, màn Quản lý tiền tố, hậu tố) cũng là sheet đo trước; màn Quản lý (`LocalNameFilterAffixManagerView`) bỏ `NavigationStack` ⇒ `VStack` + `GlassSheetTitleBar`. Vỏ bọc đóng sheet bằng `close(fallback:)`: `LocalNameFilterSuffixEditorSheet` (+ hộp Lưu riêng / chung), `QuickTranslationSurnameEditorSheet`.
- Tài liệu: `ui-conventions.md` (mục "Sheet cao vừa nội dung"), `translation.md` (đoạn nấc của màn Sửa từ).
- Chưa build (máy Windows), chưa thử trên máy — kiểm: log `📐 [PreSheet] Sửa từ · …: đo N` thay cho `📐 [FitSheet] Sửa từ|…`; màn Thêm (ô chữ gốc mở sẵn) vẫn tự focus sau khi trượt lên xong; gõ ô nghĩa / AA ở màn Thêm hậu tố không mất chữ, không tắt bàn phím. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1199] - 2026-12-02

### perf: Thêm / Sửa từ TTS, Nhân bản giọng, Nhập phim / truyện tranh, Thông tin phim đo nội dung trước khi mở; Bộ lọc tiện ích nhớ chiều cao theo tab

- Anh Bửu 2026-12-02: "tiếp tục đợt 2, làm phần còn lại", rồi duyệt "làm tiếp, commit riêng" sau bản sửa 1.3.1198.
- **Đo trước** (`.glassPremeasuredSheet`, thân `VStack` các ô — `GlassSheetTitleBar` / `GlassSheetSection` / `.glassSheetCell()`, đóng bằng `premeasuredSheetActions.dismiss()`): `AddWordSheet` (Reader + ba màn từ điển phiên âm NghiTTS / VieNeu / vtts; nút Lưu `Menu` 4 đích ở thanh tiêu đề), `EditWordSheet` (ba màn từ điển), `VieNeuVoiceCloneSheet` (sheet chọn giọng VieNeu; khối tiến trình lúc Lưu hiện thêm ⇒ sheet giãn mượt), `LocalComicImportSheet` / `LocalVideoImportSheet` (Kệ › Nhập từ file; vẫn dọn thư mục tạm ở `onDisappear` khi chưa bấm Nhập), `VideoWatchInfoSheet` (màn xem phim — `.premeasuredSheet` nền đen, giới thiệu dài thì cuộn trong sheet).
- **Chip nạp sau khi mở không làm sheet đổi cao**: hàng "Gợi ý phiên âm" của Thêm từ và hàng "Gợi ý" của Sửa từ luôn hiện, **cao cố định** (đang dựng / "Chưa có gợi ý" / dải chip cuộn ngang) — `TTSReplacementSuggestionSection` thêm kiểu `.singleRow` (mặc định `.section` giữ nguyên cho các sheet thay thế TTS còn dùng `Form`).
- **Bộ lọc tiện ích** (`ExtensionFilterSheet`): mục lọc đọc **sau** khi mở (quét script) nên không đo trước được ⇒ giữ `.fittedSheet` nhưng nhớ chiều cao **theo từng tab** (khoá có `packageId` + tab) thay vì một số chung cho mọi tiện ích ⇒ từ lần mở thứ hai của mỗi tab mở đúng cao.
- Không chuyển (ghi lý do): Dịch QT của trình duyệt (bản dịch tính sau khi mở, sheet dùng chung chỗ trình bày với Tra từ điển), Thứ tự ưu tiên rule (kéo đổi thứ tự cần `List`), "Sửa mục" của từ điển gốc (chung chỗ trình bày với màn Sửa từ Pronouns — đợt 3).
- Tài liệu: `ui-conventions.md` (mục "Sheet cao vừa nội dung"), `tts.md` (chip gợi ý `.singleRow`).
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1198] - 2026-12-02

### fix: Sửa thông tin truyện không còn hiện 2 lần; sheet tuỳ chọn truyện (⋮) đo nội dung trước khi mở — hết giật

- Anh Bửu 2026-12-02 (thử 1.3.1197, log `TangCongCac-log-1400-20261202-1054`): "sửa thông tin truyện hiển thị 2 lần", "context menu truyện bị giật"; duyệt bản diễn đạt + "làm tiếp, commit riêng" các sheet còn lại.
- **Hiện 2 lần — nguyên nhân** (log): bấm ✎ ở sheet tuỳ chọn truyện ⇒ sheet đó đóng, ngay sau đó sheet đo trước "Sửa thông tin truyện" gọi `present` lúc màn kia còn trượt xuống ⇒ UIKit **hoãn** lượt trình bày (không từ chối) nên `presentingViewController` còn `nil`; `PremeasuredSheetAnchor` tưởng bị từ chối, dựng thêm controller mới mỗi 0,1 s (log 11 lần `đo 492` trong 1,3 s rồi `❌ UIKit chưa nhận trình bày — bỏ, hạ cờ`) ⇒ vài bản được UIKit mở muộn, sheet mồ côi (Lưu / vuốt không còn ai giữ).
- **Sửa** (`PremeasuredSheetModifier`, chung mọi sheet đo trước): còn màn nào trong chuỗi trình bày đang mở / đóng (`isBeingPresented` / `isBeingDismissed`) ⇒ **chưa** `present`, chờ (thử lại mỗi 0,1 s, nay tối đa 2 s); đã `present` mà UIKit chưa nhận ⇒ giữ đúng controller đó (`pendingSheet`), lần sau thấy nó đã lên (`presentingViewController` / `isBeingPresented`) thì nhận, không dựng bản thứ hai; bỏ cuộc / nơi trình bày đổi mục / hạ cờ ⇒ bỏ lượt chờ, UIKit đã mở muộn thì đóng luôn (log `❌ [PreSheet] … UIKit mở muộn lượt đã bỏ — đóng`).
- **Giật — sheet tuỳ chọn truyện** (`BookActionSheet`, log `📐 [FitSheet] Tuỳ chọn truyện: … 399 ⇒ 377`): nay là sheet đo trước (`.glassPremeasuredSheet(item:key: "Tuỳ chọn truyện")` ở Kệ, Tìm trên kệ, Bộ sưu tập, kèm `.modelContext` cho hàng bộ sưu tập + "Chuyển sang nguồn") ⇒ trượt lên đúng chiều cao ngay lần đầu dù bìa / số dòng tên / số ô lưới / dải mất nguồn đổi theo truyện. Thân bỏ `ScrollView` riêng + `.fittedSheet`. Thao tác (Sửa thông tin, Đổi nguồn, Tải, Xoá…) phát **sau khi sheet đóng xong**, ngay trước `onDismiss` của chỗ mở (`premeasuredSheetActions.dismissThen` — mới, `PremeasuredSheetController.afterDismiss`) ⇒ sheet / trang kế mở khi không còn gì đang trượt; "Đọc tiếp" xếp hàng reader như cũ (onDismiss mở).
- Tài liệu: `ui-conventions.md` (mục "Sheet cao vừa nội dung").
- Chưa build (máy Windows), chưa thử trên máy — kiểm: bấm ✎ ⇒ một sheet Sửa thông tin, log chỉ một dòng `📐 [PreSheet] Sửa thông tin truyện: đo …`; mở ⋮ ⇒ log `📐 [PreSheet] Tuỳ chọn truyện: đo …`, không còn `📐 [FitSheet] Tuỳ chọn truyện`. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1197] - 2026-12-02

### perf: các sheet có ô nhập (Playlist mới, Ghi chú, Sửa thông tin truyện, token, cặp ngoặc, mục từ điển gốc, nhập nguồn URL) đo nội dung trước khi mở

- Anh Bửu 2026-12-02: "tiếp tục đợt 2, làm các sheet có ô nhập" (sau khi đợt 2 phần đầu 1.3.1196 CI xanh).
- **Sheet đo trước có ô nhập**: nội dung của `.glassPremeasuredSheet` nay **luôn** nằm trong một `ScrollView` (`alwaysScrolls`, mới ở `PremeasuredSheetAnchor` / `PremeasuredSheetController`; thay `scrollsWhenTall` cho sheet kính). Lý do: bàn phím làm khung sheet thấp đi ⇒ `ViewThatFits` của `scrollsWhenTall` đổi nhánh ⇒ nội dung bị dựng lại, ô nhập mất focus. `ScrollView` có chiều cao tự nhiên bằng nội dung nên đo trước vẫn đúng; cao hơn khung thì cuộn, kéo xuống ẩn bàn phím (`scrollDismissesKeyboard(.interactively)`). Sheet đợt 2 phần đầu (Thêm vào playlist, bộ sưu tập) dùng chung đường này.
- **Bảy sheet** đổi `NavigationStack` + `Form` ⇒ `VStack` các ô (`GlassSheetTitleBar` có nút Lưu / Tạo / Nhập, `GlassSheetSection`, `.glassSheetCell()`, lề chung `.glassSheetContentPadding()` — mới), giữ nguyên ô, chữ, thứ tự, focus lúc mở, kiểm lỗi, hỏi bỏ khi vuốt; đóng bằng `close()` (đo trước ⇒ `premeasuredSheetActions.dismiss()`): `PlaylistCreateSheet` (tab Playlist), `ReaderNoteEditorSheet` (Reader + mục Ghi chú của danh sách chương), `BookInfoEditView` (Kệ, Tìm trên kệ, Bộ sưu tập — chỗ mở truyền `.modelContext`), `QuickTranslationCustomTokenEditorSheet` (màn Token tùy chọn, danh sách từ của token, bảng token màn sửa rule), `QuickTranslationRuleBracketEditorSheet` (Bộ ngoặc), `BaseDictionaryEntrySheet` ("Thêm mục" của Phiên âm / Pronouns; "Sửa mục" vẫn `.sheet` vì dùng chung chỗ trình bày với màn Sửa từ của Pronouns ⇒ thân gắn `.premeasuredFallbackFitted`), `LegadoURLImportSheet` (tab Nguồn Legado, việc nhập vẫn chạy ở `onDismiss`).
- **Hỏi bỏ khi vuốt** (`confirmDiscardOnSwipe` / `SheetDismissGuardModifier`): bấm "Bỏ thay đổi" trong sheet đo trước ⇒ đóng qua `premeasuredSheetActions.dismiss()` (trước chỉ gọi `dismiss()` của SwiftUI — không quản lượt trình bày UIKit).
- Chưa làm (đợt 2 còn lại): Thêm từ / Sửa từ của từ điển TTS (`AddWordSheet`, `EditWordSheet` — dải chip gợi ý tải **sau** khi mở, cần giữ chỗ cố định trước), Nhập phim / truyện tranh, Nhân bản giọng, Tuỳ chọn truyện, Bộ lọc tiện ích, Thông tin phim, Thứ tự ưu tiên rule, Dịch QT trình duyệt.
- Tài liệu: `ui-conventions.md` (mục "Sheet cao vừa nội dung").
- Chưa build (máy Windows), chưa thử trên máy — kiểm: gõ trong các sheet trên, bàn phím không tự tắt, chữ không mất; log `📐 [PreSheet] <tên>: đo N`. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1196] - 2026-12-02

### perf: sheet Thêm vào playlist, Chọn / Thêm vào bộ sưu tập đo nội dung trước khi mở — trượt lên đúng chiều cao ngay lần đầu

- Anh Bửu 2026-12-02: "tiếp tục fix giật sheet" — đợt 2 của kế hoạch 4 đợt (anh duyệt 2026-12-01: đổi sheet `Form` sang hàng thường để đo trước được). Làm trước ba sheet chọn danh sách; sheet có ô nhập (Playlist mới, Ghi chú, các màn thêm / sửa một mục) để đợt sau, khi anh thử xong đợt này trên máy.
- **Hạ tầng** (`Views/Common/FittedSheet/`): `.glassPremeasuredSheet(item:key:onDismiss:)` / `(isPresented:key:onDismiss:)` (`GlassPremeasuredSheetChrome`) = `.premeasuredSheet` + nền kính `DrawerGlassSheetBackground` + kiểu kính cho nội dung (nền ô ẩn, `isGlassSheet`, màu nhấn `.appAccentTint()`, tông tối) + `scrollsWhenTall` (danh sách dài hơn màn tự cuộn). `GlassSheetTitleBar` (tiêu đề 22pt đậm trái + nút phải, thay `.pageTitle` + `.toolbar` — sheet đo trước không dùng `NavigationStack`), `GlassSheetSection` (thay `Section`) + `.glassSheetCell()` (ô bo 12 nền mờ như hàng sheet hub). Đóng từ trong sheet: `premeasuredSheetActions.dismiss()` (mới — hạ cờ ở nơi trình bày ⇒ đóng có hiệu ứng rồi `onDismiss`); `PremeasuredSheetController.viewDidDisappear` coi sheet bị đóng bằng đường khác (vd `dismiss` của SwiftUI) như vuốt đóng ⇒ cờ không kẹt "đang mở".
- **`PlaylistAddSheet`, `CollectionPickerSheet`, `CollectionBatchAddSheet`**: bỏ `NavigationStack` + `List` ⇒ `VStack` các ô (cùng nội dung, cùng thứ tự; "Xong" của Chọn bộ sưu tập ở thanh tiêu đề), đóng bằng `close()` (đo trước ⇒ `sheetActions.dismiss()`, đường `.sheet` cũ ⇒ `dismiss()`). Mọi chỗ mở (17) đổi sang `.glassPremeasuredSheet`: màn nghe (`AudioPlayerScreen`, trang Danh sách, nút phụ), màn xem phim (`VideoPlayerScreen`, dải tập, sheet Tất cả tập, thẻ đề xuất), `PlaylistAlbumAddButton`, `PlaylistListItemMenu`, `PlaylistAddBookActionRow`, thanh chọn nhiều của Kệ (`ShelfSelectionActionBar`), Chi tiết truyện, Kệ, Tìm trên kệ, nút kệ trong Reader / mục lục comic (`ShelfToggleFlowModifier`), hàng nút màn xem phim. Sheet đo trước là `UIHostingController` riêng ⇒ chỗ mở sheet bộ sưu tập truyền `.modelContext(modelContext)` cho `@Query`.
- Tài liệu: `ui-conventions.md` (mục "Sheet cao vừa nội dung").
- Chưa build (máy Windows), chưa thử trên máy — kiểm bằng log `📐 [PreSheet] Thêm vào playlist / Chọn bộ sưu tập: đo N` (không còn `📐 [FitSheet]` cho ba sheet này). `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

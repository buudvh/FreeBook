# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1285] - 2026-12-12

### feat: TTS — thẻ Âm lượng cho vtts, NghiTTS, VieNeu: nhân mẫu tiếng lúc phát, áp cả giọng dự phòng và nút thử giọng

- Anh Bửu: "thêm điều chỉnh âm lượng cho các tts offline" — giọng offline làm dự phòng cho giọng online to nhỏ không đều, anh tự kéo cho đều ("Anh tự kéo", không tự cân mức). Mockup đã duyệt: https://claude.ai/artifact/7ZzV3mCYhcTzJd5iFP432P.
- Thẻ "Âm lượng" (`TTSOfflineVolumeSection`) ngay dưới thẻ Tốc độ của Cài đặt TTS (trình đọc là vtts / NghiTTS / VieNeu) và của màn Giọng dự phòng; hai màn chung một mức mỗi trình đọc. 10–150 %, bước 10, mặc định 100 %, ↺ về 100 %, giải thích sau "?". Siri / TTS tiện ích không có thẻ.
- `TTSOfflineVolumeSettings`: khoá **mới** `ttsOfflineVolumePercentVtts` / `…Nghitts` / `…Vieneu` (VieNeu Nano, Turbo, đọc lai chung một mức); khoá sót `ttsVolumeOffsets` của 1.3.1047–1049 không dùng lại. Chữ đầu viết thường ⇒ sao lưu cài đặt tự mang theo.
- `TTSPlaybackVolumeStage`: nhân **mọi** mẫu PCM16 của WAV ngay trước khi tạo `AVAudioPlayer` (không dùng `AVAudioPlayer.volume`), ở mọi mức kể cả dưới 100 %; trên 100 % ghìm đỉnh mềm về −1 dBFS (`TTSPeakLimiter` — cùng phép tính bước 3 của `VttsLoudness`, cực tiểu trượt O(n); đối chiếu bằng Python trên 200 mẫu ngẫu nhiên: trùng bản cũ). WAV không phải PCM16 ⇒ để nguyên. 100 % ⇒ không đụng gì.
- Chỗ nhân (`TTSManager+OfflineVolume`, `TTSManager.swift` chỉ đổi biểu thức tại chỗ — số dòng không đổi): hàng đợi offline (`start` / `prepareNext`), trình phát online **chỉ** cho đoạn do giọng dự phòng đọc (kể cả đoạn dự phòng chèn giữa khi online chậm — tiếng online không đụng), nút ▶ thử giọng NghiTTS / vtts / VieNeu.
- Không vào khoá tổng hợp / `TTSSettingsSnapshot` ⇒ đổi mức không tổng hợp lại, tiếng đã có trong bộ đệm giữ nguyên; mức mới áp từ đoạn đưa vào trình phát sau đó (đoạn kế đã nạp sẵn trong hàng đợi giữ mức cũ).
- Log `🔊 [TTSVolume] Đoạn N trình đọc|dự phòng <tool> ×hệ số ghìm=… mẫu=… ms` (theo công tắc log) — bước nhân chạy trên main lúc đưa đoạn vào trình phát, dòng này cho biết tốn bao nhiêu.
- `TTSSettingsSliderRow` thêm tham số `valueText` (thẻ Âm lượng hiện "100%" thay kiểu "1,0×"). Ghi chú: `.claude/rules/tts.md` (đoạn Âm lượng mới), `AGENTS.md` (event center nghe qua `events()` — `PresentationEventChannel` của 1.3.1284).
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa nghe thử trên máy.

## [1.3.1284] - 2026-12-11

### fix: toast tải xong không hiện — kênh báo của phần tải, TTS, phim / nhạc không còn chết khi màn gốc bị dựng lại

- Anh Bửu: "Xem lý do vì sao tải truyện xong ko có toast". Trung tâm thông báo ghi **mọi** toast mà không có dòng "Đã xong" (cũng không có dòng "Lỗi" / "Đã hủy" nào của phần tải) ⇒ event chưa bao giờ tới `ToastManager.show`; `markCompleted` vẫn phát event như cũ.
- Nguyên nhân (đọc code, chưa xác nhận trên máy): `DownloadPresentationEventCenter` / `TTSPresentationEventCenter` / `MediaPresentationEventCenter` mỗi cái giữ **một** `AsyncStream` tạo lúc khởi động, `AppLaunchRootView` lặp `for await` trong `.task`. Task đang chờ `next()` bị huỷ (màn gốc bị dựng lại — iOS ngắt rồi nối lại scene khi app nằm nền lâu, scene phụ của Hình trong hình…) ⇒ `AsyncStream` tự `finish()` vĩnh viễn, vòng nghe mới nhận `nil` ngay ⇒ mọi toast của kênh đó mất tới khi mở lại app.
- Sửa: `PresentationEventChannel` (mới, `Common/Utils/`) — `events()` cấp mỗi vòng nghe một stream riêng, vòng nghe kết thúc thì tự gỡ; mỗi event chỉ tới người đăng ký **sau cùng** còn sống (hai màn gốc không làm toast hiện hai lần); chưa ai nghe thì giữ tối đa 20 event cho người nghe kế. Ba event center dùng kênh này (`stream` ⇒ `events()`), `AppLaunchRootView` đổi ba chỗ `for await`.
- Log `📣 [PresentationEvents] <kênh>: người nghe mới …` khi có người đăng ký lần thứ hai trở đi (theo công tắc log) — thấy dòng này là màn gốc đã bị dựng lại, đúng tình huống từng làm mất toast.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1283] - 2026-12-10

### fix: video tại chỗ — cờ đang cuộn không làm khung video vẽ lại, log khi bài tự nhảy cỡ / vị trí

- Tiếp 1.3.1282 (giật cuộn khi phát video tại chỗ trong diễn đàn). `RichInlinePlaybackCenter.isHostScrolling` thôi là trạng thái quan sát: center đẩy thẳng vào bản phát (`RichVideoPlayback.setHostScrolling`), khung tại chỗ đẩy trạng thái hiện / ẩn điều khiển (`setInlineControlsVisible`), bản phát tự tính có đóng băng số thời gian không ⇒ bắt đầu / thôi cuộn không còn làm hàng video (và lớp điều khiển) vẽ lại.
- Chẩn đoán thêm (iOS 18+, theo công tắc log, gộp tối đa một dòng / giây): chiều cao nội dung bài đổi > 2 pt, hoặc vị trí cuộn nhảy > 20 pt lúc không ai cuộn, trong khi video tại chỗ đang phát ⇒ `🎞️ [RichVideo] Video tại chỗ đang phát: cao nội dung đổi N lần (… pt), vị trí nhảy lúc không cuộn M lần (… pt)`. Bắt được cả kiểu giật trong cùng một bài dài (dòng "đầu màn hình nhảy ngược" của 1.3.1282 chỉ bắt khi bài đầu màn hình đổi).
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1282] - 2026-12-10

### fix: diễn đàn & tin tức — phát video tại chỗ không làm giật cuộn bài

- Anh Bửu: "Fix lỗi phát video tại chỗ trong diễn đàn thì bị giật scroll loạn". Chưa có log; sửa mọi cơ chế chỉ có khi video tại chỗ đang phát (1.3.1275–1276).
- Nhịp 0,5 giây của `RichVideoPlayback` đổi số giây đang xem / đã đệm ⇒ hàng thời gian vẽ lại hai lần mỗi giây ngay trong `LazyVStack` của bài (có `scrollPosition(id:)`), kể cả khi điều khiển đã tự ẩn. Nay khung tại chỗ **đóng băng** số hiển thị khi điều khiển ẩn hoặc bài đang cuộn (`setInlineTimeFrozen`, cuộn báo qua `onScrollPhaseChange` — iOS 18+, iOS 17 chỉ đóng băng khi ẩn); hiện điều khiển lại ⇒ số mới ngay. Toàn màn chạy số như cũ. Tua / kéo dùng vị trí thật (`playheadSeconds`). Gán trạng thái phát / đệm chỉ khi khác (`@Observable` báo đổi cả khi gán cùng giá trị).
- Thanh tua của khung tại chỗ (dải 28pt ngang khung) giành mọi cú kéo (`DragGesture` khoảng 0) ⇒ đặt tay lên đó vuốt cuộn thì video bị tua, bài đứng. `VideoSeekBar(yieldsVerticalDrag:)`: kéo song song với cuộn, chỉ tua khi kéo ngang, chạm vẫn nhảy tới chỗ chạm. Trình phát phim / màn nghe giữ kiểu cũ (mặc định).
- Hàng bị `LazyVStack` gỡ rồi dựng lại khi cuộn mở bằng cỡ tạm rồi mới nhảy: video 16:9 rồi sang tỉ lệ poster (poster 4:5 ⇒ lệch ~250pt), ảnh khối ô chờ 180pt rồi co / giãn theo ảnh — kể cả ảnh đã có trong bộ nhớ đệm (đọc đệm nằm trong `.task`, sau khung đầu). Nay `RichInlineVideoView` / `RichRemoteImage` đọc bộ nhớ đệm ngay lúc dựng ⇒ đúng cỡ từ khung đầu.
- Chẩn đoán: bài / khối đầu màn hình đổi rồi quay về cái cũ trong 1 giây lúc video tại chỗ đang phát ⇒ dòng `🎞️ [RichVideo] Đầu màn hình nhảy ngược …` (theo công tắc log). Còn giật thì anh bật log, gửi lại để xem dòng này.
- Còn lại: ảnh **chưa** có trong bộ nhớ đệm (lần đầu tải, hoặc bị `NSCache` nhả) vẫn ô chờ 180pt rồi co / giãn khi ảnh về.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1281] - 2026-12-10

### fix: nhãn góc icon tiện ích NSFW ghi "18+", cỡ co theo icon, icon nhỏ chỉ chấm đỏ

- Anh Bửu: "Sửa chữ nfsw ở góc mỗi cover của ext nfsw thành 18+" + "nhiều cover nhỏ tí nhưng nfsw lại y 1 size dẫn đến chữ to quá khổ" (duyệt qua /restate, chọn chấm đỏ cho icon nhỏ). `ExtensionNsfwBadge` có sàn chữ 7pt ⇒ trên icon nguồn 12pt của thẻ bìa Kệ, 14pt của hàng danh sách / mục lục, nhãn "NSFW" to hơn cả icon.
- Nhãn ghi "18+"; chữ = 0,3 × cỡ icon, trần 13pt (icon 24pt ⇒ 7pt, 36pt ⇒ 11pt, 44 / 84pt ⇒ 13pt), đệm và độ lệch ra ngoài góc tính theo cỡ chữ (trước tính theo cỡ icon ⇒ icon 84pt nhãn lệch xa).
- Icon dưới 20pt (thẻ bìa Kệ 12pt, hàng danh sách / mục lục Reader, truyện tranh, sheet nghe 14pt, Chi tiết 16pt, Tìm name 18pt) ⇒ chỉ một chấm đỏ viền trắng đường kính 0,4 × cỡ icon.
- `AGENTS.md`: thêm nhãn này vào ngoại lệ của luật "chỉ ghi NSFW" (1.3.1019) — mọi chữ khác (viên NSFW ở Khám phá, nhóm lọc ở Kệ, Cài đặt) vẫn ghi NSFW.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1280] - 2026-12-10

### fix: diễn đàn — tên chủ đề ở Kệ / Lịch sử bỏ nhãn <tag>

- Session làm tiện ích XamVN (`leech_story_ext` `504105a`) báo: tên chủ đề có nhãn (hợp đồng `<tag bg=… color=…>Thảo luận</tag> Tên`) được `ForumNewsLibraryRecorder.ensureBook` lưu thẳng làm tên sách ⇒ Kệ / Lịch sử hiện nguyên chuỗi thẻ.
- `ForumNewsLibraryRecorder.bookTitle` = `ThreadTitleTagParser.plainTitle` (bỏ nhãn, giải `&amp;` `&lt;` `&gt;`); tên chỉ có nhãn ⇒ ghép chữ các nhãn. Danh sách chủ đề vẫn vẽ nhãn thành chip như cũ.
- Sách đã tạo trước bản này giữ tên cũ (không sửa dữ liệu đã lưu).
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1279] - 2026-12-10

### fix: diễn đàn & tin tức — ảnh khối không phóng to quá cỡ thật, icon đứng riêng vẽ cỡ thật

- Anh Bửu: "Có vẻ app chưa phân biệt được giữa hình ảnh và icon ảnh nhỉ". 1.3.1275 chỉ thu nhỏ icon **nằm giữa dòng chữ** của `p` / `li` hoặc có dấu (lớp smilie / emoji, khai cỡ ≤ 40, `alt="[…]"`); icon **đứng riêng một khối** (một mình trong `<p>` / `<div>`, cạnh chữ trong `div`, không khai cỡ) vẫn thành ảnh khối và bị `RichRemoteImage` kéo to cả bề ngang như ảnh thật.
- Ảnh khối của bài (`RichBlockView.imageBlock`) phân biệt theo **cỡ thật của ảnh tải về**, không đoán theo HTML: `RichRemoteImage(limitsToNaturalSize: true)` không phóng to quá cỡ thật (1 px của trang = 1 pt, như trình duyệt); cạnh dài ≤ 120 px (`iconMaxSide`, cùng ngưỡng cỡ khai của ảnh cỡ chữ) ⇒ icon: cỡ thật, đứng đầu dòng, không bo góc; ảnh nhỏ hơn khung canh giữa; ảnh to vẫn đủ bề ngang như cũ.
- Không đổi: ảnh cỡ chữ trong dòng (`RichInlineParagraphView`), lưới ảnh, bìa bài, thẻ nhúng, trình xem ảnh (vẫn kéo đủ khung). Ô chờ tải vẫn cao 180 rồi co về cỡ icon khi ảnh về.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy — bài nào icon vẫn to thì anh gửi ảnh chụp + tên tiện ích.

## [1.3.1278] - 2026-12-10

### fix: Khám phá — bỏ tab "Trang chủ" cũ khi nguồn không còn script explore

- Log anh Bửu (1.3.1272) có hai dòng "explore lỗi: Script key 'explore' not defined" (log không ghi tên tiện ích). Đường gọi `explore` duy nhất của Khám phá là tab "Trang chủ" (`__explore__`); tải lại **cùng nguồn** (cập nhật tiện ích, đổi cấu hình) mà nguồn không còn `explore` thì `loadDiscoveryData` giữ tab cũ tới khi danh mục mới về, tab dựng lại theo `pageIdentity` mới và gọi `explore` ⇒ lỗi. Nguyên nhân **suy ra**, chưa xác nhận được tiện ích nào.
- Không còn `explore` ⇒ bỏ tab "Trang chủ" cũ ngay và chọn lại tab (`resolveCategoryId`) như nhánh có `explore`.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1277] - 2026-12-10

### fix: danh sách tiện ích — trang kế lỗi hiện lý do và "Mở link lỗi"

- Log anh Bửu (1.3.1272): Weibo trang 2 báo "phải mở Weibo bằng trình duyệt để đăng nhập / xác minh" 16 lần — chân danh sách chỉ có "Không tải được trang kế" + "Thử lại", lý do của nguồn chỉ VoiceOver đọc, không có trình duyệt để đăng nhập ⇒ bấm Thử lại mãi vẫn lỗi.
- `PaginatedNovelLoader.loadMoreErrorLink` (dựng trong `catch` như lỗi trang 1: fetch lỗi → fetch gần nhất → token trang kế / URL mục / nguồn), xoá cùng chỗ với `loadMoreError`.
- `LoadMoreFooter` trạng thái lỗi: thêm lý do (2 dòng, chữ phụ) và nút "Mở link lỗi" cạnh "Thử lại" khi nơi dùng truyền `errorLink` + `openingErrorLink` (không phải closure — giữ luật closure đuôi của 1.3.1273). `DiscoveryNovelsLayoutView` (Khám phá, Thể loại / Xem thêm) gắn `.errorLinkBrowser`: đóng trình duyệt ⇒ chép cookie rồi tải lại trang kế. Nơi dùng khác của chân danh sách chỉ thêm dòng lý do.
- bbs-ypshuo "HTTP 500" ở trang 1 trong cùng log là lỗi máy chủ của trang, app không sửa.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1276] - 2026-12-10

### feat: video diễn đàn & tin tức — toàn màn kiểu trình phát phim, khung tại chỗ cùng giao diện

- Anh Bửu: "Phát video full thì cho giống trình phát video ngang vậy". 1.3.1275 phát tại chỗ bằng `AVPlayerViewController`, toàn màn là màn của hệ thống.
- Một bản phát dùng chung (`RichVideoPlayback`, giữ ở `RichInlinePlaybackCenter`, mỗi lúc một video): khung tại chỗ và màn toàn màn cùng một `AVPlayer` ⇒ phóng to / thu về phát tiếp, không tải lại. Mỗi lúc chỉ một khung vẽ hình (`RichVideoSurface` dùng `VideoPlayerLayerView`): toàn màn thì khung tại chỗ hiện poster + "Đang phát toàn màn".
- Lớp điều khiển `RichVideoControls` cùng dáng trình phát phim (`VideoPlayerControlsOverlay`): nền chuyển màu, lùi 10 giây · phát / dừng · tới 10 giây, thanh tua `VideoSeekBar` + thời gian, nút tắt / bật tiếng, ⤢ Toàn màn; tự ẩn sau 4 giây khi đang phát (`RichVideoChromeState`). Khung tại chỗ: chạm ẩn / hiện điều khiển (lớp chạm SwiftUI riêng — không lọt xuống cử chỉ ẩn / hiện thanh đầu màn đọc).
- Màn toàn màn `RichFullscreenVideoView` (UIKit `.overFullScreen` — `RichFullscreenVideoPresenter`, màn đọc bên dưới vẫn sống): video ngang hoặc chưa biết khung ⇒ xoay ngang ngay như nút Toàn màn của trình phát phim, video dọc ⇒ toàn màn dọc; thanh trên ⌄ thoát, thanh dưới thêm Xoay + Thoát toàn màn; cử chỉ `VideoGestureLayer` kiểu toàn màn (chạm đúp ±10 giây cộng dồn, vuốt ngang tua, vuốt dọc độ sáng / âm lượng, nhấn giữ 2×) + `VideoPlayerGestureHUD`; ẩn widget nổi (`FloatingWidgetSuppression`) và giữ độ sáng phim (`VideoBrightnessKeeper`) như màn xem phim. Thoát ⇒ `VideoOrientationLock.resetForExit` về dọc.
- Dừng hẳn khi khung cuối của video khuất (cuộn đi, rời bài) mà video không ở toàn màn; thu về từ toàn màn mà sau 1 giây không còn khung nào hiện (hàng bị `LazyVStack` gỡ lúc màn nằm ngang) ⇒ dừng. Không PiP, không màn khoá, không đi `VideoPlaybackSession`; `<audio>` vẫn mở `RichMediaPlayerView`.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy: xoay ngang từ màn đọc, vị trí cuộn của màn đọc sau khi thu về, âm thanh khi TTS đang đọc / gạt im lặng (giữ như 1.3.1275, không đổi phiên âm thanh).

## [1.3.1275] - 2026-12-10

### fix: diễn đàn & tin tức — icon trong dòng chữ vẽ cỡ chữ, video phát tại chỗ, lưới ảnh Weibo

- Anh Bửu (ảnh chụp bài Weibo): "hình camera đó chỉ là biểu tượng đính kèm video thôi mà hiển thị to như vậy", "Sửa video trong diễn đàn cho phép xem tại chỗ luôn, người dùng cần full màn hình thì bấm vào xem", "Phân trang lỗi với ext baikebaidu thôi".
- **baikebaidu** (tiện ích tin tức v5 của Đường đen, giải mã để đọc): `browse.js` trả **8 mục / trang** + `data2` = số trang kế ⇒ luật cũ "≥ 10 mục / trang" dừng ở trang 1. Luật diễn đàn / tin tức của 1.3.1273 (`PaginatedNovelLoader.pagesByTokenOnly`, loại đọc từ `plugin.json` của gói đã cài) đã bắt đúng trường hợp này — không sửa thêm. Ghi chú User-Agent của `vnexpress` ở 1.3.1273 không phải nguyên nhân (anh: chỉ baikebaidu lỗi).
- **Icon 📹 vẽ to cả bề ngang**: Weibo chèn icon trước tên video `<p><img src="…video_default.png">Tên video</p>` (tiện ích bỏ hết lớp / cỡ của ảnh) ⇒ ảnh không khai cỡ nào cũng thành ảnh khối. `RichContentParser.isInlineImage`: thêm ảnh nằm **giữa dòng chữ** của `p` / `li` (`isInTextLine`: cùng dòng — tới `<br>` / thẻ khối, bỏ qua ảnh khác — có chữ; khai cỡ > 120 thì không) và `alt` ngắn dạng `[…]` (biểu cảm Weibo — `isMarkedInline`). Chỉ xét trong `p` / `li`: XenForo đặt ảnh thật cạnh chữ ngay trong `div`, ảnh đó giữ ảnh khối.
- Ảnh cỡ chữ vẽ thật (`RichInlineParagraphView`; trước chỉ ký hiệu "☺︎"): tải kèm header của bài, vẽ lại cao ~1,1 cỡ chữ, ghép vào `Text` (`renderingMode(.original)`); đang tải ⇒ ký hiệu ảnh mờ. Bản dịch: ảnh đứng trước chữ đầu tiên giữ đầu dòng, ảnh khác dồn cuối. Ảnh tải về mà to (≥ 240 × 160 px — ảnh thật lỡ nằm cạnh chữ) ⇒ vẽ đủ khung dưới đoạn. Đoạn không có ảnh giữ nguyên `Text(AttributedString)` (cách bấm link không đổi).
- **Video phát tại chỗ** (`RichInlineVideoView`): chạm ▶ ⇒ `AVPlayerViewController` nhúng ngay trong bài với nút điều khiển của hệ thống — nút phóng to của nó mở toàn màn. Player chỉ tạo khi bấm; mỗi lúc một video (`RichInlinePlaybackCenter` — bấm video khác thì video cũ dừng, về poster); hàng bị `LazyVStack` gỡ ⇒ dừng, nhả player. Không PiP (đã bỏ từ 1.3.751), không giành màn khoá (`updatesNowPlayingInfoCenter = false`); khung theo tỉ lệ poster (kẹp 4:5 … 2:1) để bấm ▶ không đổi chiều cao. Áp cả màn bài báo (dùng chung `RichBlockView`); `<audio>` vẫn mở trình phát toàn màn (`RichMediaPlayerView`). Nhấn giữ đổi gốc / bản dịch chỉ gắn cho khối có chữ (`RichContentView.OriginalToggle`) — không đè nút trình phát.
- **Ảnh của bài Weibo nhiều ảnh bị mất**: tiện ích xếp ảnh vào `<table>` mà bảng chỉ lấy chữ. `RichContentParser.tableBlocks`: một ảnh ⇒ ảnh + chú thích (chữ của bảng); nhiều ảnh ⇒ khối mới `RichBlock.gallery` (`RichImageGridView`: ô vuông 2 cột với 2 / 4 ảnh, còn lại 3 cột; chạm mở trình xem) rồi bảng chữ nếu có.
- CI của 1.3.1273 (run 48532337002) xanh, log không còn cảnh báo "backward matching". Bản này chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy — chưa kiểm chạm vào trình phát có làm ẩn / hiện thanh đầu màn đọc (cử chỉ chạm của cả danh sách) hay không.

## [1.3.1274] - 2026-12-10

### fix: tải vô hạn diễn đàn & tin tức — giữ chỗ cắm trang {0}, nối trang lỗi có "Mở link lỗi"

- Rà lại 1.3.1273 (review của Javis).
- `PaginatedNovelLoader`: nhánh diễn đàn / tin tức của 1.3.1273 bỏ mất điều kiện chỗ cắm trang `{0}` ⇒ danh sách có `input` kiểu `.../trang-{0}` mà script không trả `data2` lại dừng ở trang 1. Tách khỏi nhánh Legado (giữ nguyên): tải tiếp khi trang vừa rồi thêm mục mới **và** (còn token trang kế **hoặc** `input` có chỗ cắm trang).
- Màn đọc chủ đề: nối trang kế lỗi ⇒ hàng "Không tải được trang N" + "Thử lại" + "Mở link lỗi" (`ErrorLinkButton`, link dựng trong `catch` — `ForumThreadSession.edgeErrorLink`); đóng trình duyệt ⇒ `retry()` nối lại. Trước chỉ có "Thử lại" của `LoadMoreFooter` — diễn đàn chặn Cloudflare / captcha không có lối ra (bản từng trang 1.3.1269 có nút này ở mọi trang).
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1273] - 2026-12-10

### fix: tin tức & diễn đàn tải vô hạn — danh sách qua trang 2, chủ đề cuộn nối trang

- Anh Bửu: "Tin tức phần phân trang của tin tức ko hoạt động, chỉ xem được trang 1", "Sửa lại phân trang đọc tin tức và diễn đàn thành load vô hạn".
- **Section Khám phá tự nạp không bao giờ nạp trang 2**: `ExploreLazySectionView` gọi `LoadMoreFooter(phase:token:) { … }` — closure đuôi không nhãn bị Swift 5 khớp **ngược** vào `onRetry` (log CI 48521238524: "backward matching of the unlabeled trailing closure is deprecated; label the argument with 'onRetry'") ⇒ `onAppear` rỗng, cuộn tới cuối chỉ thấy vòng xoay. Gắn nhãn `onAppear:`. Cùng lỗi ở `NameSourceSearchView` (Tìm trong tiện ích name, 1.3.1268) — sửa luôn.
- **Danh sách tiện ích diễn đàn / tin tức** (`PaginatedNovelLoader`, Khám phá / Thể loại / Xem thêm): đi luật của mục khám phá Legado — tải tiếp khi còn token trang kế **và** trang vừa rồi thêm mục mới (bỏ điều kiện ≥ 10 mục / trang; trang web chuyển về trang 1 ⇒ dừng, chân không xoay mãi). Loại đọc từ `plugin.json` một lần (`ExtensionContentKind.resolve(localPath:)`); truyện / phim / âm thanh giữ luật cũ.
- **Màn đọc chủ đề cuộn vô hạn** (`ForumThreadSession`, `ForumThreadContentView`): các trang đã tải là một dãy liền, bài nối thành một danh sách, giữa hai trang có vạch "Trang N"; gần cuối (3 bài cuối hoặc chân) ⇒ nối trang kế, lỗi ⇒ "Thử lại" ở chân (bài đã tải giữ nguyên), hết token / trang không thêm bài ⇒ "Hết chủ đề". Mở giữa chừng (Kệ, nhảy trang) ⇒ hàng "Tải trang trước" ở đầu, bấm mới tải (không tự tải khi cuộn lên — chèn bài lên trên làm nội dung nhảy), tải xong cuộn về bài đầu cũ. Id dự phòng theo vị trí (`#i`, lặp ở mọi trang) thêm số trang; id của script / `floor:` bỏ trùng giữa các trang.
- Trang đang đọc = trang của bài đầu màn hình ⇒ nhãn "Trang i/N" ở header và tiến độ (`currentChapterIndex` = trang, `currentChapterPage` = bài trong trang — nghĩa lưu không đổi). Bỏ thanh dưới ‹ Trang trước · ☰ · Trang sau › (`ForumThreadBottomBar`); "Danh sách trang" chuyển vào ngăn kéo ⋯, chạm trang đã tải ⇒ cuộn tới, chưa tải ⇒ dựng lại dãy từ trang đó.
- Màn đọc bài báo không có phân trang (một bài) — không đổi. Tiện ích mẫu `vnexpress` v1 (repo `leech_story_ext`) gửi UA mặc định iPhone của app ⇒ VnExpress trả trang di động (`article.art_item`, không có `article.item-news` / `a.next-page`) — thử curl 2026-12-10; chưa sửa (ngoài repo này).
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1272] - 2026-12-10

### fix: lỗi biên dịch DiscoveryCategoryTabView (packageId tuỳ chọn)

- CI 48520345344 (lần biên dịch đầu của 1.3.1268–1.3.1271) báo `DiscoveryCategoryTabView.swift:129/130`: `packageId` của view là `String?` nhưng `ExtensionContentKind.resolve(packageId:)` và tham số `packageId` mới của `DiscoveryNovelsLayoutView` cần `String` ⇒ `packageId.map { … }` / `packageId ?? ""`.

## [1.3.1271] - 2026-12-10

### fix: dấu "đã đọc" ở danh sách diễn đàn / tin tức tự cập nhật khi quay về từ màn đọc

- Anh Bửu: "sửa luôn dấu đã đọc không tự cập nhật" (phát hiện còn lại của review mức cao 1.3.1270).
- `ForumNewsReadMarks` là kho có khoá, không phát thay đổi ⇒ hàng `ForumNewsListRow` đọc `isRead` trong `body` giữ chữ / màu cũ tới khi danh sách tự vẽ lại. Thêm mốc `ForumNewsReadMarks.Revision` (`@MainActor @Observable`, tăng khi một mục **mới** được đánh dấu — đọc lại mục cũ chỉ dời thứ tự, không tăng); hàng đọc mốc trước khi tra ⇒ vẽ lại ngay khi màn đọc ghi dấu.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1270] - 2026-12-10

### fix: diễn đàn & tin tức — nút kệ bật ngay lần mở đầu, không ghi tiến độ khi chưa có sách

- Review mức cao (anh Bửu chọn) hai commit 1.3.1268 / 1.3.1269 trước khi push.
- **Nút kệ ở header màn đọc bị khoá** khi mở chủ đề / bài báo chưa có trong thư viện: sách tạo trong `recordOpen` **sau** khi phiên đã `phase = .loaded`, còn màn đọc chỉ tra lại `Book` lúc `phase` đổi ⇒ `bookExists` của màn vẫn `false` (bài báo không bao giờ đổi `phase` nữa ⇒ khoá suốt phiên). Nay `bookExists` của `ForumThreadSession` / `NewsArticleSession` được theo dõi, màn đọc tra lại khi nó đổi.
- `ForumNewsLibraryRecorder.ensureBook` trả `Bool` (có `Book` sau lượt này); thiếu tên / tạo lỗi ⇒ phiên giữ `bookExists = false` và **không** ghi tiến độ (trước gán cứng `true` ⇒ mỗi lần cuộn ghi tiến độ cho sách không tồn tại, log ❌), lần mở sau thử tạo lại.
- Chưa sửa: dấu "đã đọc" của hàng danh sách (`ForumNewsReadMarks`) không tự vẽ lại khi quay về từ màn đọc.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1269] - 2026-12-10

### feat: Diễn đàn & tin tức — tiện ích forum / news, màn đọc kiểu Reader, bộ vẽ HTML gốc

- Anh Bửu (grill-me 2026-12-10, plan `Docs/Plans/2026-12-10-plan-forum-news-extension.md`, mockup F1–F6 bản 2 đã duyệt): loại tiện ích `forum` / `news` của vbook. `ExtensionContentKind.forum/.news` (nhóm "Diễn đàn" / "Tin tức"), item `type: forum|news` của tiện ích bất kỳ cũng mở thẳng màn đọc; loại theo sách lưu ở `ForumNewsBookKindStore`. Tìm kiếm chung bỏ hai loại (`SearchExtensionScopePolicy.searchKinds`), Tìm một nguồn vẫn chạy.
- Danh sách: hàng ván / chủ đề / bài báo `ForumNewsListRow` (chip `<tag>`, ghim / khoá / hot, "đã đọc" — `ForumNewsReadMarks`) ở Khám phá, Thể loại, Tìm một nguồn. Khám phá: section `news_hero`, `news_list`, `board_list`, `thread_list`, section tự nạp `script` + `input` (cuộn tiếp ở section cuối), action / tab / thể loại `explore` (`ExplorePageView`).
- Bộ vẽ HTML / Markdown gốc SwiftUI: `RichContentParser` (+ `RichEmbedDetector`, `RichMarkdownParser`) ⇒ `RichBlock`, `RichContentView` (ảnh có header, trình xem ảnh, video / âm thanh AVPlayer, embed xem trước + phát tại chỗ, trích dẫn thu gọn, bảng).
- Màn đọc `ForumNewsReaderScreen`: chữ theo cài đặt Reader, dịch ba cấp + nút dịch Reader, nhấn giữ khối ⇒ chữ gốc; chủ đề phân trang ‹ ☰ › (`ForumThreadSession`, token trang `ForumThreadPageStore`, sheet `ForumPageListSheet` 0,88), bài báo + Ý kiến (`NewsArticleSession`, `AllCommentsView`). Vào Lịch sử / Kệ như truyện (`ForumNewsLibraryRecorder`): `currentChapterIndex` = trang, `currentChapterPage` = bài / khối (nghĩa thứ tư). Sheet nhấn giữ ẩn Đổi nguồn / Tải / Xuất; kiểm chương mới bỏ qua.
- Tiện ích mẫu `vnexpress` ở repo `leech_story_ext` (đã push). Chưa build / chưa thử trên máy (Windows).

## [1.3.1268] - 2026-12-10

### feat: Name từ tiện ích — loại tiện ích "name" lấy bộ name từ trang truyện vào Name riêng

- Anh Bửu (grill-me 2026-12-10, plan `Docs/Plans/2026-12-10-plan-name-extension.md`, mockup N1–N5 đã duyệt): loại tiện ích mới `type: "name"` (riêng của Tàng Công Các) — `search.js` tuỳ chọn + `name.js(url)` ⇒ `{ title, packs: [{ title, source, content, error?, link? }] }` (`ExtensionManager+NameSource`, model `NameSourcePack`). `ExtensionFilterGroups.nameGroup` ("Lấy name") ⇒ `ExtensionContentKind.unsupported` (không vào Khám phá / Tìm kiếm); `ExtensionUrlMatcher.candidates` bỏ tiện ích name (không nhận nhập truyện / dịch trang).
- Reader › … › "Name từ tiện ích" (ngay dưới Lọc name local, `ReaderView+NameSource`, toàn màn `NameSourceScreen` + `NameSourceSession`): chọn tiện ích, tìm theo tên gốc hoặc dán link (link chi tiết khớp `regexp` ⇒ điền sẵn), danh sách bộ (giữ / loại / mới, "✓ Đã lưu N", nguồn lỗi + Mở link lỗi, ↻), **duyệt từng bộ** trong `ReaderAINameReviewSheet` (`.nameSource`, ⚙ Luật lọc, chip Tất cả · Giữ · Bị loại · từng lý do).
- Lọc dòng như trang get-name (`NameSourceLineFilter`, `NameSourceFilterRule`): bỏ luật trùng VP chung (dùng badge NE / VP + so nghĩa), thêm "Không phải name"; dòng bị loại **gạch** (`LocalStrike.autoFiltered` + `AIExtractedName.autoFilterReason`), ↶ phục hồi; đổi luật (sheet `NameSourceFilterRulesSheet`, `UserDefaults` `nameSourceFilterRules`, chung mọi truyện) giữ chỉnh tay. "Sai dạng" khoá bật (dòng sai dạng không thành hàng).
- Nhớ lần lấy gần nhất mỗi truyện: `NameSourceResultStore` (`name_source_results/<sha256(bookId)>.json`) — Dung lượng chung hàng `nameFilterDrafts`, Dọn rác, xoá truyện, đổi nguồn (chép khi đích chưa có).
- Tiện ích mẫu `stv.name`, `wikidich.name` ở repo ext `leech_story_ext` (đã push). Chưa build / chưa thử trên máy (Windows).

## [1.3.1267] - 2026-12-10

### feat: viên về chương ở hai mục lục ẩn khi hàng chương đó còn trên màn

- Anh Bửu: "nút về chương ở hai mục lục phải ẩn nếu chương đó còn thấy được" (duyệt qua /restate) — đổi luật "luôn có mặt" của 1.3.1265.
- `ChapterTOCVisibleRows` (mới, `Views/Common/ChapterTOCPanel/`): hàng báo hiện / khuất theo `onAppear` / `onDisappear` của ô `List`, đếm theo số lần (dựng lại danh sách có thể báo hiện của hàng mới trước khuất của hàng cũ); lớp thường, không `@Observable` ⇒ cuộn không làm danh sách vẽ lại. Chỉ hàng của chính chương đang đọc / đang phát mới hẹn kiểm (`scheduleCheck`, gộp 0,15 s ⇒ viên không nháy lúc dựng lại danh sách), đổi thì đẩy vào một `@State Bool`.
- **Mục lục Reader**: cả danh sách đủ lẫn kết quả tìm báo hiện / khuất; viên hiện khi `!isCurrentChapterRowVisible`; mở sheet (danh sách tự cuộn tới chương đang đọc) coi như đang hiện; mỗi lần `scrollToCurrentChapter` cuộn xong (mở sheet, đổi chương, bấm viên) kiểm lại sau 0,3 s — nạp trang từ DB có thể lâu.
- **Mục lục sheet nghe**: cùng cách; TTS sang chương mới lúc sheet đang mở ⇒ kiểm lại.
- Hiện / ẩn: phóng / thu từ góc dưới phải (`ChapterTOCCurrentChapterPill.transition` + `.animation`), không mờ dần (alpha < 1 tắt nhoè của kính). Lề dưới chừa sẵn giữ nguyên ⇒ danh sách không nhảy.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1266] - 2026-12-10

### fix: lọc name local — danh xưng tên người theo "Nghĩa đứng" của hậu tố Nhân danh

- Anh Bửu: "fix lỗi chuyển hậu tố thành trước tên nhưng không được cập nhật trước tên, bấm nút qt nó mới hoạt động" (duyệt qua /restate).
- Nguyên nhân: bộ ghép nghĩa tên người (`LocalNameFilterMeaningBuilder.person` + đường tên Nhật `japanesePerson`) luôn nối nghĩa danh xưng vào **sau** phần tên — bảng `personSuffixes` của `LocalNameFilterSetup` chỉ nhớ chữ + nghĩa, không nhớ vị trí. Địa danh / tổ chức / thuật ngữ và đường tên Latin vốn đọc vị trí; nút QT ở màn Sửa từ đi đường khác (bóc lõi rồi `Split.assemble` theo vị trí) nên bấm QT mới ra đúng. Lưu hậu tố xong màn duyệt có ghép lại nhưng ra y nghĩa cũ ⇒ "ghép lại 0 name".
- Sửa: `LocalNameFilterSetup.personTitlePosition(of:)` (vị trí của hậu tố Nhân danh; danh xưng lấy từ từ điển ⇒ sau); `LocalNameFilterMeaningBuilder.titled` ghép "Trước tên" ⇒ "trưởng lão Ban Sâm". Đường "-kun" của kính ngữ Nhật giữ nguyên. Áp cho cả lượt lọc mới lẫn ghép lại ở màn duyệt / gói tạm.
- Bộ ghép lại nhận danh xưng 1 chữ đã dùng khi nghĩa trước **kết thúc hoặc mở đầu** bằng nó (`singleCharacterTitle`) — đổi "Nghĩa đứng" qua lại không mất danh xưng.
- `rulesVersion` 6 → 7 ⇒ mọi gói name tạm ghép lại một lần (nghĩa đã sửa tay giữ).
- Bản Python tham chiếu (`lacpipe.py` / `name_meaning.py`) không có trên máy này — chưa chép luật sang. Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1265] - 2026-12-10

### feat: viên về chương đang đọc ở mục lục Reader và mục lục sheet nghe

- Anh Bửu: "thêm nút về chương đang đọc ở góc dưới của mục lục ở reader và mục lục của sheet nghe", rồi duyệt mockup sửa: "nút về chương đang đọc hãy hiển thị tên chương đang đọc, hạn chế 1 dòng và độ rộng, không cần icon".
- `ChapterTOCCurrentChapterPill` (mới, `Views/Common/ChapterTOCPanel/`): viên kính `FloatingGlassBackground` dạng `Capsule` cao 36 góc dưới phải, chữ = tên chương (rỗng ⇒ "Chương N"), một dòng, rộng tối đa 60% bề ngang vùng chứa (`containerRelativeFrame`), dài thì cắt "…", ngắn thì co theo chữ; luôn có mặt; neo `.mediaDiscAnchor(.button)`. Danh sách chừa lề dưới `bottomContentInset` để hàng cuối cuộn lên khỏi viên.
- **Mục lục Reader** (`ReaderChapterListView+List`): tên = tên chương ở đầu trang Reader (`getChapterTitle`, đã dịch) — `ReaderView` → `ReaderChapterListHost` (vào `==`) → `ReaderChapterListView.currentChapterTitle`. Chạm ⇒ `scrollToCurrentChapter` (hàm sẵn có lúc mở sheet); đang lọc theo ô tìm ⇒ xoá chữ tìm rồi cuộn sau 0,1 s.
- **Mục lục sheet nghe** (`TTSQuickChapterList`): tên = `TTSManager.displayTitle(for:)` của chương đang phát, tính trong viên (đọc `TranslationDisplayRevision` như hàng). Chạm ⇒ xoá chữ tìm (`onClearSearch`, sheet giữ ô tìm) + `scrollToPlayingRequest` — chỉ cuộn, không đổi chương. Lề trên 4 giữ, lề dưới 4 cũ thay bằng chỗ chừa cho viên.
- Log `📑 [ReaderTOC]` / `📑 [TTSTOC] Viên về chương …`. Mục lục truyện tranh, danh sách tập phim, tab Mục lục của Chi tiết không đổi (ngoài phạm vi).
- Hai loại tiện ích mới anh nhắc cùng lượt (lấy name từ trang truyện; diễn đàn / tin tức của vbook) chuyển sang phiên `/grill-me` riêng, chưa code.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1264] - 2026-12-10

### chore: dọn rules.md sau khi gỡ Debug Server, xoá hẳn thư mục Tools/VSCode

- Anh Bửu: "dọn luôn rules.md và xoá thư mục VSCode đi".
- `Docs/CodeGraph/rules.md`: bỏ mục "Quy chuẩn cho debug server (1.3.303)"; mục "Quy chuẩn cho đường cài mới của debug server (1.3.325)" rút thành "Danh tính `packageId` của đường cài tiện ích" (còn hai đường kho + import zip, bỏ luật riêng của cài nháp / cổng duyệt); mục trace (1.3.302) còn 3 luật cho lớp phát trace của `JSExecutor` (luật 4 về `ExtensionDebugEntrypoint` hết hiệu lực), ghi rõ sink luôn `nil` ở production; `installOrigin` ghi rõ `debugServer` chỉ còn trên bản ghi cũ; gạch luật "Script Editor Run must reuse the debug pipeline".
- Chú thích còn nhắc type đã gỡ: `ExtensionSyncCommandBuilder`, `ExtensionMetadataEditor`, `JSBuiltInLibrary`, `ExtensionPackageLayoutMigrator`, `ExtensionDebugEvent` (chỉ chữ, không đổi code).
- Xoá 288 file còn lại của `Tools/VSCode/FreeBookExtDebug` (`.vsix`, `node_modules`, `out`) — 1.3.1263 chỉ gỡ mã nguồn của extension, các file build này vẫn nằm trong git (lượt trước em báo nhầm là ngoài git).

## [1.3.1263] - 2026-12-10

### chore: gỡ Debug Server (LAN) và extension VS Code đi kèm

- Anh Bửu: "dọn luôn debug server LAN đi" (lúc duyệt mockup làm gọn Cài đặt).
- Xoá máy chủ WebSocket cho VS Code và mọi thứ chỉ nó dùng (22 file): `Services/Extensions/Debug/Server/*` (server, launcher, kết nối, router + lệnh nháp / Legado, cổng duyệt cài, giao thức, địa chỉ mạng, trạng thái), `Debug/Staging/*` (kho nháp `extension-drafts/`, kiểm tra, cài nháp, manifest / metadata nháp), `ExtensionDebugRunner`, `ExtensionDebugScriptScanner`, `ExtensionDebugEntrypoint`, màn `Views/Settings/Debug/*`; hàng "Debug Server (LAN)" ở Cài đặt › Nhà phát triển; lời gọi xoá nháp + bật lại server lúc mở app (`MainTabView`). Xoá cả `Tools/VSCode/FreeBookExtDebug` (client VS Code của server) và dòng giới thiệu ở `README.md`.
- **Giữ**: lớp phát trace của `JSExecutor` (`ExtensionDebugEventSink` + `Event` / `EventHub` / `Session` / `SourceLocation` — sink luôn `nil` ở production, gỡ cần sửa lõi chạy JS), `ExtensionDebugRedactor` (Legado chẩn đoán dùng), `LegadoCorpusRunner` (màn Kiểm tra nguồn Legado dùng), hằng `Extension.installOriginDebugServer` (bản ghi cũ từng cài qua server vẫn có huy hiệu debug).
- **Dọn đồ còn sót**: `ExtensionDebugServerRetirement.removeLeftovers()` chạy nền mỗi lần mở app (chỗ gọi cũ ở `MainTabView`) — xoá khoá `extDebugServerEnabled` / `extDebugServerPort` / `extDebugAutoApproveInstall` và thư mục `extension-drafts/` nếu còn; `JunkPaths.protectedComponents` bỏ "extension-drafts".
- `NSLocalNetworkUsageDescription` (project.yml) đổi lời — không còn nhắc server debug; giữ khoá vì trang web / nguồn trên mạng nội bộ vẫn cần quyền này.
- `Docs/CodeGraph/rules.md` vẫn còn mô tả debug server (chưa sửa — tài liệu quy phạm, chờ anh quyết). Ghi chú `extensions-js.md` cập nhật. Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1262] - 2026-12-10

### feat: làm gọn Cài đặt — Quản lý rule dịch, Trợ lý AI, Video & âm thanh, Dung lượng

Anh Bửu tick 7 mục sau khi em rà Cài đặt, duyệt mockup https://claude.ai/artifact/XSnn6HKC2A2JaSqascuib6 ("duyệt").

- **Quản lý rule dịch** (`QuickTranslationRulesView`): nhóm "Bộ rule" = "Bộ chung · N rule · M tắt ›" + "Tên chương · N rule ›" (chạm mở danh sách) thay 7 hàng số liệu (Đang dùng, Rule đã nạp, Đang tắt, Cảnh báo, Mã bộ rule, Nạp lúc, Rule quá phức tạp) + dòng chân + 2 lối vào danh sách; hàng cam "N lỗi / cảnh báo ›" chỉ khi có; nguồn / mã / giờ nạp / dòng quá phức tạp vào nút "?" của nhóm. Nhóm "Cấu hình" = token + thứ tự ưu tiên.
- **"Hướng dẫn viết rule" thành dòng cuối bong bóng "?"**: `SectionHelpButton` / `SectionHelpHeader` có thêm `actionTitle:` + `action:` (tuỳ chọn) — bấm thì đóng bong bóng rồi mới chạy hành động (đẩy trang).
- **Bỏ trang "Thử nhanh một câu"** (`QuickTranslationRuleTesterView` xoá) — trùng sheet "Thử rule" ở pill đầu danh sách rule; ô "Chế độ token" của trang dời vào sheet (luôn hiện, `showsTokenModePicker` bỏ), chiều cao lần đầu của sheet 290 → 370.
- **Cài đặt dịch thuật**: bỏ nút "Làm mới dữ liệu dịch" — trùng mục "Làm mới dữ liệu" của menu mọi thẻ (cùng `refreshTranslationData`); đang làm mới thì mọi thẻ báo "Đang xử lý..." thay vòng xoay của nút cũ.
- **Trợ lý AI**: màn chính còn danh sách profile + nhóm "Khác" (Tài khoản Google, Tùy chỉnh Prompt, Lịch sử chat — trước mỗi cái một nhóm). Chi tiết + tham số của profile dời nguyên sang trang "Sửa profile" (`AISettingsView+ProfileEditor`, đẩy bằng `navigationDestination`, dùng chung state / hàm của màn): Profile · API keys (giải thích vào "?") · Model · Tham số & kiểm tra · Xoá (xoá xong quay về). Hàng profile: vòng tròn = chọn profile đang dùng; khối chữ + "›" = chọn rồi mở "Sửa profile". Bỏ nút "Dọn dẹp tất cả phiên chat" (màn Lịch sử chat có sẵn).
- **Video & âm thanh**: màn Âm thanh (`AudioSettingsView`, chỉ 1 công tắc) xoá, "Tự phát bài gợi ý" thành nhóm cuối "Âm thanh · khi hết bài" của `VideoSettingsView` (cùng khoá `AudioAutoNextPolicy`); hàng Cài đặt đổi thành "Video & âm thanh", mọi chú thích / chữ trợ giúp nhắc đường dẫn cũ đổi theo.
- **Dung lượng**: hàng "Tự động xoá truyện lâu không đọc" (`StaleBookCleanupRow` mới, chữ phụ "Tắt" / "Quá N ngày") ngay dưới "Tự động dọn"; bỏ khỏi Cài đặt › Thư Viện.
- Hai chỗ khác mockup: (1) chưa có rule thì "Tải bộ rule mặc định" hiện **thêm** dưới hàng "Bộ chung · Chưa có rule" (mockup ghi "thay") để vẫn vào được danh sách thêm rule tay; (2) mở "Sửa profile" của profile nào là chọn profile đó luôn — `AIConfiguration.updateActiveProfile` vốn đặt profile được sửa làm đang dùng, màn cũ cũng chỉ hiện chi tiết của profile đang chọn.
- Ghi chú: `translation.md`, `ui-conventions.md`, `audio-playlist.md`, `storage.md`. Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1261] - 2026-12-10

### chore: bỏ màn thử "Thử nhịp dọc header" ở Cài đặt › Ghi log

- Anh Bửu tick "Bỏ \"Thử nhịp dọc header\"" khi em rà màn thử / chẩn đoán trong Cài đặt (phần giảm IPA anh chọn bỏ qua: "không có chỗ nào gọn hơn nữa thì thôi").
- Xoá thư mục `Sources/Views/Settings/Logs/HeaderSpacingLab/` (5 file — màn đo nhịp dọc header tạm từ 1.3.1026, chú thích ghi "gỡ khi đã áp xong") và hàng mở nó ở mục Chẩn đoán của `LogSettingsView`. `PageHeaderLayoutProbe` giữ (đầu dò chung của `PageTitleModifier`).
- Chưa build được (Windows). `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1260] - 2026-12-10

### feat: trình đọc mặc định đổi từ Siri sang vtts

- Anh Bửu: "điều tra xem trình đọc mặc định hiện tại là gì, nếu là siri thì sửa thành vtts" (duyệt qua /restate, chọn "Chuyển hết sang vtts").
- Điều tra: chưa có khoá `ttsTool` thì app lấy **Siri** (`"system"`) ở `TTSManager.init` và `@AppStorage` của `ReadingSettingsSection`; đường lùi Google TTS đã gỡ (`GoogleTTSRetirement.fallbackTool`) cũng là Siri.
- Đổi cả ba sang vtts: `TTSManager.init` + `ReadingSettingsSection` ⇒ `TTSManager.VttsSettings.tool`; `GoogleTTSRetirement.fallbackTool` ⇒ `VttsTTSService.tool` (enum không thuộc MainActor, không dùng `VttsSettings`), log + doc đổi Siri → vtts. Giọng mặc định giữ `VttsVoice.defaultVoice` (nu-10, đóng sẵn — đọc được ngay, không tải, không cần mạng).
- Máy chưa từng đổi trình đọc ⇒ sang vtts; máy đã chọn trình đọc khác (NghiTTS, VieNeu, vtts, tiện ích) giữ nguyên. Khoá chỉ ghi khi `tool` đổi ⇒ máy từng chọn Siri lúc mặc định đã là Siri không có khoá nên cũng sang vtts — chọn lại Siri một lần là giữ.
- Rules: `tts.md` (đoạn "Trình đọc mặc định = vtts" + đoạn Google TTS đã gỡ), `AGENTS.md`.
- Chưa build được (Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1259] - 2026-12-10

### feat: tự động sao lưu Google Drive mặc định tắt, gỡ nút bật / tắt VPN 1.1.1.1

- Anh Bửu: "Google Drive mặc định tắt nhé", "bỏ phần bật tắt vpn 1.1.1.1 giúp tôi" (duyệt qua /restate; chọn "Tắt hết" cho máy chưa từng gạt công tắc).
- **Drive**: `DriveAutoBackupPolicy.isEnabled` thiếu khoá ⇒ `false` (trước `true`), công tắc `DriveAutoBackupSettingsView` cùng mặc định. Máy chưa từng gạt công tắc — kể cả máy đang sao lưu lên Drive — thành tắt, phải vào Cài đặt bật lại; máy chưa đăng nhập Drive hết bị nhắc "chưa đăng nhập Google Drive" mỗi 24 giờ. Telegram vẫn mặc định tắt.
- **VPN 1.1.1.1**: bỏ mục "VPN 1.1.1.1" ở Cài đặt › Mạng & DNS (hai nút, hai ô tên phím tắt, "Cách tạo phím tắt", "App chạy phím tắt lần cuối"), dòng "VPN 1.1.1.1" trong sheet hub (`FloatingHubVPNRow`, `runVPNShortcut`, `onRunVPNShortcut`), xoá `VPNShortcutLauncher`, `VPNShortcutRunner`, `VPNShortcutGuideView`. Giữ DNS mã hoá và trang hướng dẫn đổi DNS / IP cả máy (`SystemDNSGuideView`). Khoá `vpnShortcut*` cũ để nguyên trong `UserDefaults`.
- Rules: `network-dns.md`, `floating-pills.md`.
- Chưa build được (Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1258] - 2026-12-10

### feat: bộ lọc AdBlock tự tải lại khi còn thiếu dữ liệu, không chờ lần mở app sau

- Anh Bửu: "để adblock tự tải dữ liệu khi thiếu đi" (từ 1.3.1256 app không đóng gói bộ lọc nào).
- Trước: bộ chưa có chỉ được tải lúc mở app (`warmUp`) hoặc khi bật bộ đó; lượt đó hỏng (máy offline, AdGuard lỗi) ⇒ trình duyệt chạy không luật tới lần mở app sau / bấm "Cập nhật ngay".
- `AdBlockRuleListProvider.downloadMissingIfNeeded()`: bộ đang bật chưa có file tải về ⇒ xếp một lượt nạp + tải bộ thiếu; giãn ≥ 60 s giữa hai lượt, chỉ sau `warmUp`, bỏ qua khi đang cập nhật. Gọi ở mỗi lần webview áp luật chặn (`WebContentConfigurator.apply`) và mỗi lần app quay lại (`MainTabView`, `scenePhase == .active`). Log `🛡️ [AdBlock] Còn bộ lọc đang bật chưa có dữ liệu ⇒ tự tải`.
- Rules: `browser.md`.
- Chưa build được (Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1257] - 2026-12-10

### fix: gợi ý chữ Hán hiện ngay chip Hán Việt, bảng nghĩa dựng nền không chặn luồng; AdBlock dùng tạm rule list cũ khi chưa tải

- Review mức cao (anh Bửu: "review mức cao") trên 1.3.1255 + 1.3.1256 trước khi push, sửa 4 điểm:
  - **Bảng nghĩa dựng trong `NSLock` trên task tách rời của mỗi lượt gõ** ⇒ nhiều luồng pool concurrency bị chặn vài giây (TTS, tải chương… đứng theo). Nay `VietPhraseMeaningIndex.prepare` dựng một lần trên task nền, mọi lượt chờ chung (`await`); đường tra đồng bộ chỉ đọc `readyIndex`.
  - **Sửa từ điển riêng truyện làm dựng lại cả bảng** (khoá nhớ là `publicationRevision`, `invalidate(bookId:)` cũng tăng): thêm `TranslationDictionaryState.globalRevision` (chỉ `update` tăng) + `globalSnapshot()`; bảng nghĩa và bảng âm đảo nhớ theo số này.
  - **Chip Hán Việt phải chờ dựng bảng nghĩa** (lần gõ đầu sau mở app chậm cỡ giây, trước 1.3.1255 vài ms): `ChineseQuerySuggester.suggestions` trả `Result` — bảng chưa sẵn ⇒ chỉ đoạn Hán Việt, trả ngay; `SearchChineseSuggestionBar` hiện ngay rồi `await prepareMeaningIndex()` và tra lại để thêm đoạn nghĩa.
  - **AdBlock**: máy lên từ bản có bộ lọc đóng gói mà chưa từng tải ⇒ rule list biên dịch từ bản đóng gói còn trong WebKit được dùng tạm (`AdBlockRuleListProvider.loadFilter`, cùng `compilerKey`) tới khi tải xong — trước sửa thì trình duyệt chạy không luật lúc chưa tải được.
- Rules: `translation.md` (đoạn gợi ý chữ Hán qua nghĩa).
- Chưa build được (Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1256] - 2026-12-10

### feat: dữ liệu tải về chuyển sang kho HF TangCongCacData, bảng tên Nhật và bộ lọc AdBlock tải khi cần, IPA bỏ mã nguồn espeak

- Anh Bửu: "config repo raikiri1498/TangCongCacData huggingface và clone về máy này (ở D:\Study)", "chuyển tất cả dữ liệu của app và repo mới này", "thay đổi đường dẫn tải về repo này", "sau này lưu dữ liệu mới vào repo này"; hỏi thêm "còn dữ liệu gì bị tích hợp vào app có thể tách ra để giảm bớt dung lượng ipa không?" ⇒ chọn bỏ mã nguồn espeak + chuyển AdBlock + tên Nhật. Lựa chọn: bố cục **theo chức năng**, **giữ nguyên** ba kho cũ, cấu hình Trusted Publisher + README.
- **Kho mới** `raikiri1498/TangCongCacData` @ `25cd290e` (clone ở `D:\Study\TangCongCacData`): `tts/nghitts/` ← `raikiri1498/nghitts` @ `7dee7c20`, `tts/vieneu/` ← `raikiri1498/VieNeu-TTS` @ `0d5d13ce`, `translate/` + `name-filter/lac/` ← `datasets/raikiri1498/vietpharse` @ `0df8c84a`, `name-filter/NameFilterJapaneseNames.json` ← bản đóng trong app. 157 file so sha256 với kho cũ: khớp hết; các commit app đang ghim (VieNeu `3486d7da`, LAC `73bb76d4`) chỉ khác ở README ⇒ máy đã tải không phải tải lại. Trusted Publisher (GitHub `buudvh/FreeBook`, `main`, `vieneu-nano-static.yml`) thêm trên Settings của kho qua Chrome; README gốc ghi nguồn, giấy phép, bố cục.
- **App**: hằng mới `AppDataRepository` (`Services/AppData/`). Đổi: `NghiTTSClient` + từ điển tiếng Nhật VieNeu ⇒ `tts/nghitts/` (`main`); `VieNeuModelMirror` (thêm `directory`) + `VieNeuCoreMLPackage` ⇒ `tts/vieneu/` ghim commit mới; `QuickTranslationRuleStore` + `TranslationManager.downloadDefaultDictionaries` ⇒ `translate/` (`main`); `LACModelMirror` + mô hình đoán tên Latin ⇒ `name-filter/lac/` ghim commit mới (sha manifest / file giữ nguyên). CI `vieneu-nano-static.yml` ⇒ `tts/vieneu/nano-static/` của kho mới.
- **Bảng tên Nhật tải khi cần** (port nhánh nháp `claude/jp-names-hf-later` anh hoãn ngày 2026-12-01): bỏ `Sources/Resources/Translation/NameFilterJapaneseNames.json` (~1 MB); `LocalNameFilterJapaneseNamesStore` (ghim commit + sha256 + kích thước qua `LACPinnedFile` — tách từ `LocalNameFilterLatinModelStore`, thêm `directory`) + `LocalNameFilterJapaneseNamesGate` (async, nạp một lần mỗi phiên app); lượt lọc / gói tạm / màn duyệt nạp rồi truyền bảng vào `LocalNameFilterEngine` / `LocalNameFilterMeaningComposer(japaneseNames:)`; nút Nhật tự tải, lỗi ⇒ toast "Không tải được bảng tên Nhật". `LocalNameFilterJapaneseNames.shared` bỏ.
- **AdBlock không đóng gói** (bỏ `Sources/Resources/AdBlock/` ~4,4 MB, `adblock_bundled_meta.json`, `Scripts/update_adblock_snapshot.py`, dòng `.gitattributes`): bộ chưa tải luôn tới hạn tải từ `filters.adtidy.org`; lần đầu trình duyệt chạy không luật tới khi tải xong. Không đặt bản sao lên kho mới (AdGuard là nguồn mới nhất — lệch nhỏ so với bản diễn đạt anh duyệt).
- **IPA bỏ `dictsource/` + `phsource/` của espeak** (bước 5 của `build-ipa.yml`, ~15 MB nén): app chỉ đọc `espeak-ng-data/`. Ước IPA 49 MB ⇒ ~32 MB nén (chưa đo trên bản build này).
- Dấu "đã qua tự kiểm" Core ML nhận cả commit cũ `0d5d13ce` (`VieNeuCoreMLPackage.verifiedRevisions`, vẫn kiểm sha256 manifest) ⇒ máy đã tự kiểm không phải biên dịch + kiểm lại chỉ vì đổi kho.
- `PrefetchResult` tách khỏi `NghiTTSClient.swift` (luật một kiểu chính mỗi file — script soát lại vì file bị sửa).
- Luật: `AGENTS.md` (mục "Dữ liệu tải về của app = một kho Hugging Face"), `ci-release.md`, `browser.md`, `name-filter-engine.md`; memory `app-data-hf-repo`.
- Chưa build được (Windows), chưa thử trên máy: tải giọng NghiTTS / VieNeu / Core ML / LAC / tên Nhật / AdBlock từ đường mới. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

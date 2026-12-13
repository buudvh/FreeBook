# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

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

## [1.3.1293] - 2026-12-12

### fix: toast tải xong không hiện — kênh báo của phần tải, TTS, phim / nhạc không còn chết khi màn gốc bị dựng lại

- Anh Bửu: "Xem lý do vì sao tải truyện xong ko có toast". Trung tâm thông báo ghi **mọi** toast mà không có dòng "Đã xong" (cũng không có dòng "Lỗi" / "Đã hủy" nào của phần tải) ⇒ event chưa bao giờ tới `ToastManager.show`; `markCompleted` vẫn phát event như cũ.
- Nguyên nhân (đọc code, chưa xác nhận trên máy): `DownloadPresentationEventCenter` / `TTSPresentationEventCenter` / `MediaPresentationEventCenter` mỗi cái giữ **một** `AsyncStream` tạo lúc khởi động, `AppLaunchRootView` lặp `for await` trong `.task`. Task đang chờ `next()` bị huỷ (màn gốc bị dựng lại — iOS ngắt rồi nối lại scene khi app nằm nền lâu, scene phụ của Hình trong hình…) ⇒ `AsyncStream` tự `finish()` vĩnh viễn, vòng nghe mới nhận `nil` ngay ⇒ mọi toast của kênh đó mất tới khi mở lại app.
- Sửa: `PresentationEventChannel` (mới, `Common/Utils/`) — `events()` cấp mỗi vòng nghe một stream riêng, vòng nghe kết thúc thì tự gỡ; mỗi event chỉ tới người đăng ký **sau cùng** còn sống (hai màn gốc không làm toast hiện hai lần); chưa ai nghe thì giữ tối đa 20 event cho người nghe kế. Ba event center dùng kênh này (`stream` ⇒ `events()`), `AppLaunchRootView` đổi ba chỗ `for await`.
- Log `📣 [PresentationEvents] <kênh>: người nghe mới …` khi có người đăng ký lần thứ hai trở đi (theo công tắc log) — thấy dòng này là màn gốc đã bị dựng lại, đúng tình huống từng làm mất toast.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1292] - 2026-12-11

### fix: Nghe diễn đàn / tin tức — chạm đĩa mở đúng màn, giữ token trang, cờ dịch khớp màn

- Review mức cao (anh Bửu: "Review kỹ rồi push") commit 1.3.1291 trước khi push.
- Chạm bìa / tên ở đĩa nghe (`openCurrentlyPlayingReader` ⇒ `ShelfView`): route dựng tiện ích từ `extensionInfo` — TTS diễn đàn / tin tức không có ⇒ mở màn với tiện ích rỗng (lỗi "chưa cài" hoặc thành Reader chữ), còn vị trí là ID dòng TTS. Nay truyện có nguồn chương ngoài lấy tiện ích của phiên (`sessionTranslationPackageId` — chỉ khi có nguồn ngoài, truyện TXT tự nhập giữ như cũ) và vị trí qua `TTSExternalChapterSource.progressIndex`.
- `ForumThreadSession.remember` gộp với `ForumThreadPageStore` trước khi ghi — trước đó ghi đè bản trong RAM, làm mất token các trang phía sau mà nguồn TTS vừa biết (TTS đọc trước màn, màn nối trang theo ⇒ TTS không mở được trang sau).
- `startSpeaking` nhận `translationEnabled` của màn (`translator.contentOptions.translates`, có gợi ý "nguồn tiếng Trung") — TTS tự tra thiếu gợi ý ⇒ màn hiện bản dịch mà TTS đọc chữ Trung.
- `TTSExternalChapterSource.progressIndex`: truyện có nguồn mà dòng chưa rõ ⇒ 0 (không ghi -1 làm chỉ số bài).
- Chưa build được (Windows), chưa thử trên máy; `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1291] - 2026-12-11

### feat: diễn đàn & tin tức — Nghe (TTS tự sang trang, tô câu), Phiên âm và Thay thế ở bong bóng bôi đen

- Anh Bửu: "thêm chức năng nghe cho tin tức và diễn đàn đi, thêm thay thế tts và phiên âm nữa"; chốt qua AskUserQuestion: hết trang **tự sang trang sau**, mỗi bài đọc **tên người viết rồi nội dung**, màn **tô câu như Reader**, **có** nút tai nghe nổi. Plan `Docs/Plans/2026-12-11-plan-forum-news-tts.md`.
- Bong bóng bôi đen một hàng **Nghe | Phiên âm · Copy · Dịch · Thay thế · Tìm** (≈317pt). Phiên âm / Thay thế mở đúng `AddWordSheet` / `AddTTSReplacementSheet` của Reader (chữ đang bôi đen, thay thế riêng theo `bookId` của chủ đề / bài).
- TTS — **nguồn chương ngoài** `TTSExternalChapterSource` (`TTSExternalChapterProvider`): 7 chỗ TTS tải chữ chương (nạp trước, chuyển chương, nhảy chương ở Mục lục, đọc lại khi dịch lại / đổi bộ dịch / phồn → giản) gọi `TTSExternalChapterSource.load` thay `ChapterContentRepository.shared.load`; truyện có nguồn ngoài lấy chữ từ nguồn. `progressSnapshot` quy ID dòng về chỉ số bài / khối (`progressIndex`) ⇒ tiến độ diễn đàn / tin tức vẫn đúng nghĩa cũ.
- `ForumNewsTTSProvider`: chương = trang ("Trang i/N"), trang màn đã tải dựng chữ sẵn, trang chưa có tải bằng `posts.js` (token ở `ForumThreadPageStore`, ghi token trang sau, nối chương vào hàng đợi `updateChaptersQueue`); tin tức một chương. `ForumNewsTTSScript` dựng mỗi dòng một mục ("Tên:" + chữ khối đoạn / tiêu đề / trích dẫn / danh sách; bỏ ảnh, bảng, mã, media), kèm khoá khối + dòng con. Hai hàm token / ghi nhớ trang dời vào `ForumThreadPageStore.Pages` (`token(for:)`, `remembering`) cho phiên đọc và nguồn TTS dùng chung; `ForumThreadSession.parse` mở cho nguồn TTS.
- Lối vào: ô Nghe (đọc từ dòng chứa chỗ bôi đen — khoá khối truyền `RichContentView.blockKeyPrefix` ⇒ `RichBlockView.blockKey` ⇒ `RichSelectableText`) + nút tai nghe nổi 52pt kính góc dưới phải (`.mediaDiscAnchor(.button)`; đang phát chủ đề / bài này ⇒ tạm dừng / phát tiếp; không ⇒ đọc từ bài / khối đầu màn hình). Không đọc tên chương: `showChapterTitle_<bookId>` = `false`.
- Tô câu: `ForumNewsTTSFollower` nghe `TTSManager.playbackSnapshot` (chỉ khi màn mở) ⇒ dòng ⇒ khoá khối + dòng con ⇒ `RichTTSHighlightCenter` tô thẳng `textStorage` của khối (màu `ReaderTheme.highlightUIColor` như Reader; chữ TTS khác chữ hiện / chưa có vùng câu ⇒ tô nhạt cả dòng con; gỡ vệt trả lại nền gốc — chữ mã có nền riêng). Bài / khối đang đọc đổi ⇒ cuộn tới (`ForumThreadSession.follow(itemId:)`, `NewsArticleSession.follow(block:)`; TTS sang trang chưa tải ⇒ màn `loadNext`); người đọc tự kéo ⇒ thôi cuộn theo tới lần bấm Nghe / tai nghe sau.
- Chưa build được (Windows), chưa thử trên máy; `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Giới hạn: đoạn có ảnh cỡ chữ đọc nhưng không tô; bản dịch tiện ích của màn khác bản TTS dịch ⇒ tô cả dòng.

## [1.3.1290] - 2026-12-11

### feat: diễn đàn — tên chủ đề đầy đủ ở đầu nội dung

- Anh Bửu (bản 1.3.1289): "hết giật rồi, nhưng title của topic bạn để trên header không thấy được", "mockup lại đi". Tên chủ đề ở dòng 1 header chỉ một dòng, bị nút dịch / kệ / ⋯ chiếm chỗ ⇒ cắt còn vài chữ. Mockup 4 khung (hiện tại, A khối tên đầu nội dung, B tên 2 dòng trên header, C chạm tên xem đủ) — anh chọn **A**.
- `ForumThreadContentView.titleBlock`: trên cùng phần đã tải, tên chủ đề đầy đủ nhiều dòng (bỏ thẻ `<tag>`, dịch như header — `translator.metaText`), cỡ / đậm như tên bài báo, dòng phụ "tên nguồn · N trang" (bỏ phần không có), vạch mảnh dưới. Nằm ngoài `scrollTargetLayout` (không làm lệch "bài đầu màn hình" / bù offset khi chèn trang trước); chèn trang trước thì khối vẫn ở trên cùng. Header giữ một dòng như cũ.
- Chưa build được (Windows), chưa thử trên máy; `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1289] - 2026-12-11

### fix: diễn đàn — tự tải trang trước mỗi lần một trang, bù offset để không giật khi chèn

- Anh Bửu (bản 1.3.1288): "vẫn còn giật khi cuộn lên đầu", "tôi lướt lên nhưng load tận 4 5 chương".
- Tải dây chuyền: hàng "Tải trang trước" có `onAppear` tự tải, mà hàng đổi vòng xoay ↔ nút mỗi lần tải xong ⇒ `onAppear` bắn lại ⇒ tải tiếp khi người đọc còn ở đầu; cộng thêm màn nhảy về đầu sau khi chèn làm bài đầu trang mới hiện ⇒ lại tải. Sửa: bỏ tự tải ở hàng đó; tự tải chỉ theo `previousLead` (3) bài đầu dãy và **mỗi lần một trang** — `ForumThreadSession.previousArmed` tắt khi bắt đầu tải, chỉ bật lại khi bài đầu màn hình cách đầu dãy ≥ 3 bài (người đọc cuộn qua trang vừa chèn).
- Giật: `scrollPosition(id:)` không giữ được chỗ khi chèn lên trên (nhất là lướt mạnh chạm đầu). Thêm `ForumPrependScrollKeeper` (view UIKit trong suốt làm nền nội dung, tìm `UIScrollView` cha): `prependToken` tăng cùng lượt với `items` ⇒ chụp chiều cao + offset trước khi dàn; trong 0,8 s, mỗi lần chiều cao nội dung tăng (chèn bài, LazyVStack đo lại bài vừa chèn) ⇒ cộng đúng phần tăng vào offset ngay trong lượt dàn (KVO `contentSize`). Lần đổi đầu cho thấy SwiftUI đã tự giữ chỗ ⇒ không cộng lần hai.
- Log chẩn đoán (theo công tắc log): `📜 [ForumScroll] Chèn trang trước: cao +N pt, bù offset a → b` hoặc `… SwiftUI đã tự giữ chỗ` — còn giật thì anh bật log, gửi lại.
- Chưa build được (Windows), chưa thử trên máy; `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1288] - 2026-12-11

### fix: diễn đàn — cuộn lên tới đầu dãy là tự tải trang trước, không phải bấm nút

- Anh Bửu: "tải trang trước của tin tức và diễn đàn phải bấm nút rất bất tiện". 1.3.1273–1287 hàng "Tải trang trước" ở đầu chủ đề chỉ tải khi bấm (cố ý, sợ chèn bài lên trên làm nội dung nhảy).
- Anh dặn thêm "tránh giật nhảy nhé". Trang trước **tải sớm**: một trong 2 bài đầu dãy hiện (`ForumThreadSession.itemAppeared` ⇒ `preloadPrevious`; hàng đầu dãy hiện ra cũng gọi) ⇒ thường đã có sẵn trước khi cuộn tới đầu. Bỏ qua khi đang tải, lần trước lỗi (hàng thành nút "Thử lại", không tự thử lại) hoặc màn còn cuộn dở tới một bài (`scrollTarget` — mở lại từ Kệ đúng bài cũ).
- Chèn lên trên **không cuộn bù** nữa (trước: đặt `scrollTarget` = bài đầu cũ, 0,15 s sau mới cuộn ⇒ nội dung nhảy rồi giật lại): `scrollPosition(id:)` của `ForumThreadContentView` giữ bài đầu màn hình đứng yên. Để nó luôn bám bài thật: hàng "Tải trang trước" đưa ra **ngoài** `scrollTargetLayout` (VStack bọc LazyVStack), lề dưới header thành `contentMargins` thay view đệm (view đệm là đích cuộn — ở sát đầu nó thành "bài đầu màn hình", chèn là bài thật bị đẩy xuống); bỏ cuộn về đầu theo `pageGeneration` (dựng lại dãy đã đưa màn về `.loading`, khung cuộn dựng mới).
- Bài báo (`article.js`) chỉ một trang, không có hàng này.
- Chưa build được (Windows), chưa thử trên máy (độ nhảy lúc chèn); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1287] - 2026-12-11

### fix: diễn đàn & tin tức — bôi đen lại đúng chỗ cũ vẫn hiện bong bóng, link trong bài mở chắc chắn

- Review mức cao (anh Bửu: "Review kỹ hơn trước") trên hai commit 1.3.1285–1286 chưa push.
- `RichSelectableText`: bỏ bộ lọc "vùng chọn y như lần trước" — bỏ chọn bằng code (bấm một ô của bong bóng, chạm ra ngoài) có thể không gọi delegate ⇒ chọn lại đúng chữ cũ không hiện bong bóng. Nhịp chờ 0,12 s đã gộp lần báo trùng.
- Link trong chữ mở qua bộ nhận chạm riêng tra `.link` dưới ngón tay (TextKit 1, điểm phải nằm trong khung glyph); `primaryActionFor` trả `nil` cho link để không mở hai lần. Lý do: lớp cha `ReaderUITextView` chặn `UITextInteraction` chỉ đọc, chưa chắc tương tác link của UIKit còn chạy (Reader không có link nên chưa ai thử).
- Danh sách trang diễn đàn: viên "về trang đang đọc" bỏ lề phải / dưới cộng thêm lần hai (viên đã tự đệm `trailingInset` / `bottomInset`) ⇒ cùng chỗ với mục lục Reader / sheet nghe.
- Chưa sửa, cần thử trên máy: chạm đúp xem gốc có kèm bôi đen một từ không; chạm chữ có còn ẩn / hiện header không (và trễ ~0,3 s do chờ chạm đúp); lớp bắt chạm ra ngoài chặn kéo tay nắm vùng chọn (giống Reader).
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1286] - 2026-12-11

### feat: diễn đàn & tin tức — bôi đen chữ trong bài, bong bóng một hàng Copy · Dịch · Tìm

- Anh Bửu (duyệt mockup qua /restate): "thêm các option bôi đen của reader cho tin tức/diễn đàn. Trừ ghi chú và dấu trang/phiên âm", "tái cấu trúc thành 1 hàng"; màn chưa có TTS và chữ bài chưa qua lọc rác nên anh chọn bỏ thêm Nghe, Thay thế, Xoá ⇒ còn **Copy · Dịch · Tìm**. Menu hai hàng của Reader giữ nguyên.
- Đoạn / tiêu đề của bài (kể cả trong trích dẫn, danh sách) vẽ bằng `RichSelectableText` khi màn đọc gắn `RichTextSelectionController` vào môi trường: khuôn text view của Reader (`AutoSizingTextView` TextKit 1, chặn menu hệ thống, báo vùng chọn sau 0,12 s, bong bóng đi theo khi cuộn), link vẫn mở trình duyệt trong app. Chữ đổi (dịch xong, đổi gốc / dịch) ⇒ bỏ vùng chọn. Chưa bôi đen được: đoạn có ảnh cỡ chữ, ô bảng, chú thích ảnh, tên chủ đề / người, bình luận.
- `ForumNewsSelectionMenu`: một hàng 3 ô, ô / nền / chỗ đặt tách ra dùng chung với Reader (`SelectionMenuItemLabel`, `.selectionMenuBubble()`, `SelectionMenuPlacement` — `FloatingSelectionMenu` gọi lại các mảnh này, hình không đổi). Copy chép chữ đang bôi đen; Tìm tra Google trong trình duyệt của màn; Dịch mở panel Dịch của truyện tranh (`ComicDefinitionSheet`, thêm `Request.initialSelection`): câu gốc = chữ khối sau phồn → giản, vùng chọn ánh xạ về câu gốc (`ForumNewsTextTranslator.definitionRequest` — bản QT dựng lại span bằng `contentWithMapping`, bản dịch tiện ích ⇒ chọn cả câu), khối không có chữ Hán ⇒ toast.
- Xem chữ gốc của một khối đổi từ nhấn giữ sang **chạm đúp** (`RichContentView.OriginalToggle`) vì nhấn giữ nay để bôi đen.
- Sửa kèm: `ForumNewsTextTranslator.sync` bỏ bản QT đã nhớ khi `TranslationDisplayRevision` đổi — trước đó sửa từ điển / rule (Từ điển truyện, nay cả panel Dịch) xong bài vẫn hiện bản dịch cũ.
- Chưa build được (Windows), chưa thử trên máy: cử chỉ chạm đúp / chạm ẩn header trên text view UIKit, link, vị trí bong bóng. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1285] - 2026-12-11

### fix: mục lục — viên "về chương đang đọc" hiện / ẩn tức thì, không làm giật danh sách

- Anh Bửu (duyệt qua /restate): hiện / ẩn nút về chương đang đọc khi hàng chương đó khuất / hiện "đang làm giật UI do hiệu ứng xuất hiện của nút", "bỏ hiệu ứng đi, để ẩn hiện đơn giản thôi".
- Nguyên nhân (đọc code, chưa đo trên máy): cờ hiện / ẩn viên là `@State` của chính view chứa `List` (mục lục Reader, mục lục sheet nghe) ⇒ mỗi lần đổi, cả thân danh sách dựng lại trên main giữa lúc cuộn (sheet nghe còn dựng lại mảng mọi chương và so khoá từng chương); lần đổi nằm trong `withAnimation(.spring)` ⇒ `List` cập nhật kiểu có hiệu ứng; phóng / thu `.scale(0.01)` vẽ lại lớp kính nhoè (`FloatingGlassBackground`) mỗi khung hình.
- Sửa: `ChapterTOCVisibleRows` thành `@Observable` (bộ đếm hàng `@ObservationIgnored`), kết quả kiểm ghi vào `isTargetRowVisible` (chỉ gán khi khác); view mới `ChapterTOCCurrentChapterPillSlot` là chỗ duy nhất đọc cờ ⇒ viên hiện / ẩn chỉ vẽ lại chỗ đặt viên. Bỏ `transition` / `animation` của `ChapterTOCCurrentChapterPill` và `withAnimation`; `.transition(.identity)` giữ hiện / ẩn tức thì. Áp cho mục lục Reader, mục lục sheet nghe, danh sách trang diễn đàn.
- Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. Chưa thử trên máy.

## [1.3.1284] - 2026-12-11

### fix: Name từ tiện ích — lưu gói name không còn làm app văng

- Anh Bửu: "lỗi crash app khi nhấn lưu vào vp riêng ở gói name của name tiện ích" (duyệt qua /restate), kèm file crash LiveContainer 2026-12-11 09:27: `EXC_CRASH SIGABRT`, luồng chính, `swift_beginAccess` → `swift::fatalError` ngay khi một tác vụ `async` chạy xong — Swift chặn đọc / ghi chồng một biến.
- Nguyên nhân: `NameSourceSession.markSaved` viết `run?.reviews[packId]?.savedCount = (run?.reviews[packId]?.savedCount ?? 0) + saved`. Gán qua chuỗi `?.` mở quyền **ghi** `run` trước khi tính vế phải, vế phải lại **đọc** `run` ⇒ đọc trong lúc đang ghi một thuộc tính của class (`@Observable`) ⇒ `fatalError`. Mọi lần lưu thành công (VP riêng lẫn Name riêng) đều tới dòng này trong `await MainActor.run` của `NameSourceScreen.save` ⇒ văng sau khi đã ghi file (dữ liệu lưu được, chỉ dấu "✓ Đã lưu N" của bộ chưa kịp nhớ).
- Sửa: chép `PackReview` ra biến riêng, cộng `savedCount`, gán lại. Quét toàn `Sources/`: không còn chỗ nào gán qua `?.` mà vế phải đọc cùng biến gốc.
- Log app không có dòng nào vì công tắc log tắt và crash không qua `AppLogger`. Chưa build được (Windows); `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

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

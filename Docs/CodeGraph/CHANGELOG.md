# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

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

## [1.3.1327] - 2026-12-15

### feat: trình duyệt — thêm "Tìm trong trang" ở ngăn kéo ⋮

- Anh Bửu yêu cầu (plan 2026-12-15 mục 9): ngăn kéo ⋮ của trình duyệt có "Tìm trong trang", dùng thanh tìm sẵn của iOS.
- `BrowserDrawerMenuContent`: hàng "Tìm trong trang" (icon `doc.text.magnifyingglass`) ở nhóm "Trang này", ngay sau "Dịch trang"; mờ ở Home (không có trang web), như "Sao chép link" / "Chia sẻ".
- `BypassWebView` (+Actions): `findInPage(_:)` bật `isFindInteractionEnabled` rồi `findInteraction?.presentFindNavigator(showingReplace: false)` trên tab đang xem; `findInteraction` nil ⇒ log `❌`.
- `BypassBrowserTabStore.makeTab`: bật `isFindInteractionEnabled` cho mọi tab ngay khi tạo.
- Rủi ro: ngăn kéo nằm ở cửa sổ riêng (không bao giờ làm cửa sổ key) và chạy action ngay khi bắt đầu trượt ra — thanh tìm cần first responder ở cửa sổ chính; theo code thì được, chưa kiểm trên máy.
- Chưa build (Windows), chưa thử máy.

## [1.3.1326] - 2026-12-15

### fix: tốc độ tải không tính chương đã có sẵn đi qua tức thì

- Sửa tiếp việc "tab Tải hiện tốc độ tải và thời gian còn lại" (3d507ce0), phát hiện khi soát lại: tải tiếp một tác vụ (sau khi tắt app, hoặc truyện đã đọc nhiều chương) thì các chương đã có trong kho đi qua gần như tức thì — vd 150 chương trong 2 s rồi mới tải thật ~4 chương/phút ⇒ bộ đo báo "~300 chương/phút · còn <1 phút" suốt cửa sổ 3 phút.
- `DownloadRateEstimator.record`: bước tới cách bước trước < 0,15 s (`instantStepGap`) coi là chương có sẵn ⇒ không tính là đã tải: dời mọi mẫu lên đúng phần tiến độ đó, mốc cuối lấy thời điểm này (dãy chỉ có mốc đầu thì thời gian của loạt có sẵn cũng không bị tính).
- Đính chính thân commit trước: tốc độ tính tới "bây giờ" nhưng màn hình chỉ vẽ lại khi tiến độ đổi ⇒ lúc tải đứng, dòng chữ giữ số cũ tới bước kế (ghi trong doc của type).
- Rủi ro: nguồn thật sự nhanh hơn ~400 chương/phút cũng bị coi là chương có sẵn ⇒ không hiện ước tính (tác vụ xong rất nhanh nên ít ảnh hưởng).
- Chưa build (Windows), chưa thử máy.

## [1.3.1325] - 2026-12-15

### feat: truyện tranh — ảnh phóng to có nút Lưu vào Ảnh và Chia sẻ

- Anh Bửu yêu cầu (kế hoạch 2026-12-15, ý 4): trình xem ảnh phóng to của truyện tranh có "Lưu vào Ảnh" (dùng `BrowserPhotoSaver`) và "Chia sẻ" (`ShareSheet`, không `ShareLink`); byte ảnh lấy từ cache sẵn có; lưu xong báo toast.
- `ComicZoomScreen`: trình xem bọc trong `ZStack(alignment: .topLeading)` (trình xem tràn màn, nút nằm trong vùng an toàn); góc trên trái hai viên tròn 38pt cùng kiểu nút đóng UIKit góc phải (nền đen 55 %, icon trắng 17pt nửa đậm): `square.and.arrow.down` "Lưu vào Ảnh", `square.and.arrow.up` "Chia sẻ". Đang lấy ảnh / đang lưu ⇒ khoá hai nút.
- Ảnh gốc (`fullResolutionImage`): `ComicImageLoader.shared.data(for:)` — tra cache đĩa trước (màn đọc đã ghi byte trang khi hiện; truyện tải offline đọc file), chỉ khi cache đã bị dọn mới tải lại từ nguồn; lỗi / không giải mã được ⇒ dùng bản đang hiện (đã thu nhỏ theo bề ngang màn). Ảnh lưu / chia sẻ không kèm lớp dịch.
- Lưu: `BrowserPhotoSaver.save` ⇒ toast "Đã lưu ảnh vào Ảnh"; lỗi (kể cả không cho quyền) ⇒ toast "Không lưu được ảnh — kiểm tra quyền Ảnh trong Cài đặt" + log ❌. Chia sẻ: `.sheet(item:)` với `ShareSheet` (dùng lại `BrowserShareRequest` làm item), gắn ở cụm nút chứ không chồng lên `.sheet` Dịch của cùng view.
- `project.yml`: câu xin quyền thêm ảnh (`NSPhotoLibraryAddUsageDescription`) trước chỉ nhắc trình duyệt ⇒ thêm "ảnh truyện tranh đang phóng to".
- Rủi ro: hai nút góc trên trái che một góc nhỏ của ảnh / lớp dịch (chạm khối dịch dưới nút không được); trang webtoon rất dài giải mã đủ cỡ khi lưu tốn RAM một lúc.
- Chưa build (Windows), chưa thử máy.

## [1.3.1324] - 2026-12-15

### feat: tab Tải hiện tốc độ tải và thời gian còn lại của tác vụ tải truyện

- Anh Bửu yêu cầu (kế hoạch 2026-12-15, ý 13): dòng tiến độ của tác vụ tải nối thêm "· ~4 chương/phút · còn ~1 giờ 10 phút", tính bằng trung bình trượt trên các mẫu `progressCount` gần đây, chưa đủ mẫu thì ẩn; hub dùng chung dòng này; tải vẫn tuần tự.
- `DownloadRateEstimator` (mới, `Services/Download/`): mẫu `(thời điểm, tiến độ)` mỗi lần tiến độ đổi, cửa sổ 180 s, tối đa 120 mẫu; tốc độ = (tiến độ mới nhất − cũ nhất) / (bây giờ − mốc cũ nhất) ⇒ tải đứng lâu thì tốc độ tụt, thời gian còn lại tăng; cần ≥ 3 lần đổi tiến độ trải ≥ 20 s. Tiến độ lùi (thử lại từ 0) / xong ⇒ xoá mẫu; tác vụ im quá 10 phút tự dọn. Khoá `NSLock`, đọc được từ thread bất kỳ. Chữ: ≥ 1 mục/phút ⇒ "~N chương/phút", chậm hơn ⇒ "~N chương/giờ"; còn lại "<1 phút" / "~N phút" / "~H giờ M phút".
- `DownloadManager+TaskStore.updateProgress`: ghi mẫu ở mọi lần gọi, **trước** nhịp phát ~10 lần/giây của `@Published tasks` (một dòng — file đang 399 dòng).
- `DownloadTask.rateEstimateText` (`DownloadTask+ActivityText`): chỉ tác vụ tải truyện chữ / truyện tranh đang chạy (tải video đã có phần trăm của tập, tác vụ xuất bỏ qua); nối vào `activityDetail` (hub "Đang chạy" + màn Thông báo) và `DownloadTrackerView.progressText` (tab Tải) — cùng một câu.
- Rủi ro: mẫu đầu là mốc 0 lúc vừa nạp mục lục ⇒ vài chục giây đầu tốc độ hơi thấp hơn thật; chữ dài trên hàng hub có thể bị cắt đuôi.
- Chưa build (Windows), chưa thử máy.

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

# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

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

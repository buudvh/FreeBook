# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1427] - 2026-12-25

### feat: lệnh nhanh /qt, /find, /names trong Trợ lý AI

- Mockup đã duyệt: https://claude.ai/artifact/U9viMyBdByhESrX6iEvsWL (khung 5, 6). Gõ `/` trong khung chat của Trợ lý AI thì hiện bảng lệnh ngay trên ô nhập.
- `/qt` dịch câu chữ Hán bằng từ điển của app, có nút Chép. `/find` tìm tên Việt hoặc chữ Hán trong các chương đã tải, kết quả theo chương, chạm số chương để mở. `/names` đếm Name / VietPhrase riêng của truyện, liệt kê từ trùng mà khác nghĩa và lớp đang được dùng, có nút Mở từ điển.
- Ba lệnh chạy trên máy: không gọi AI, không cần API key, dùng được với cả provider web.
- Chưa thử trên iPhone.

## [1.3.1426] - 2026-12-25

### feat: xếp và xoá model của provider AI, giữ câu trả lời bị cắt

- Anh Bửu: "phần model trong provider sửa lại để dễ xoá, thay đổi vị trí model". Mockup đã duyệt: https://claude.ai/artifact/U9viMyBdByhESrX6iEvsWL.
- "Sửa profile" có trang "Danh sách model": chạm tên để chọn, thùng rác để xoá, kéo ba gạch để đổi chỗ, chọn nhiều để xoá một lượt, xoá nhầm thì hoàn tác. Menu chọn model trong khung chat xếp theo thứ tự này. Sheet thêm provider dùng cùng các hàng.
- "Load từ API" mở bảng tick chọn, model mới thêm vào cuối; không còn ghi đè danh sách nên thứ tự và model đã xoá được giữ. Provider mới không còn ghi sẵn tên model cũ.
- Đoạn chat cũ có model đã bị xoá thì tự chuyển sang model đang chọn và báo ở đầu khung chat.
- Câu trả lời bị cắt vì giới hạn độ dài có nút "Viết tiếp"; đứt mạng giữa chừng thì giữ phần đã nhận, có nút "Trả lời lại", không còn bị lặp chữ. Claude trả lời dài hơn trước (giới hạn 4096 lên 32000 token).
- Chưa thử trên iPhone.

## [1.3.1425] - 2026-12-24

### fix: chỉ đổi bìa được khi đang bấm sửa ở Chi tiết sách

- Anh Bửu: "Bấm sửa trong chi tiết sách mới cho mở thay đổi cover". Mockup đã duyệt: https://claude.ai/artifact/2c5Mzhb2eAdrkvEgXCA96R.
- Lúc xem, bìa là ảnh thường. Bấm ✎ thì nút máy ảnh hiện trên bìa và chạm bìa mở popup "Đổi ảnh bìa". Lưu ở popup đó đổi bìa ngay; Huỷ phần sửa tên không trả lại bìa cũ.
- Bản Android chưa đổi. Chưa thử trên iPhone.

## [1.3.1424] - 2026-12-24

### feat: nút của app cho phim nhúng trang

- Anh Bửu: "Đè các nút của trình phát nhúng vào bằng trình phát của app, luôn giữ trình phát của app" (mockup đã duyệt). Phim nhúng của mọi tiện ích, trừ YouTube: khi phim chạy thật thì giao diện trang bị ẩn, hình phủ kín khung, dùng nút phát / tua / tốc độ / tắt tiếng / tập kế / toàn màn / khoá, cử chỉ và phụ đề của app như phim thường.
- Lúc trang đang nạp hoặc chạy quảng cáo, trang vẫn giữ nút và nhận chạm. Ngăn kéo `⋯` có hàng "Dùng nút của trang" để trả nút cho trang; "Hẹn giờ tắt" dùng được với phim nhúng.
- App nhớ giây đang xem của phim nhúng và mở lại đúng chỗ. Phụ đề tiện ích khai kèm track `webview` nay được nạp.
- Sửa kèm: vòng tự phát của trang nhúng dừng hẳn khi phim đã chạy, trước đây có thể bấm phát lại sau khi phim bị dừng trong phút đầu.
- Phim nhúng vẫn không có cửa sổ nhỏ, màn khoá, chọn chất lượng, tải và tự sang tập kế. Chưa thử trên iPhone.

## [1.3.1423] - 2026-12-24

### fix: giữ tên, tác giả và bìa tự sửa khi lấy lại chi tiết từ nguồn

- Anh Bửu: "Giữ bản tự sửa". Trước đây mở hoặc kéo làm mới màn Chi tiết của truyện có nguồn thì tên, tác giả, URL bìa tự sửa bị thay bằng bản của nguồn.
- `BookInfoEditStore` (mới) nhớ từng trường đã sửa ở popup "Chi tiết sách" theo truyện; mọi chỗ chép thông tin từ nguồn vào `Book`, bản nhớ chi tiết và màn Chi tiết / xem phim đều giữ trường đó. Trường chưa sửa, giới thiệu và mục lục vẫn cập nhật theo nguồn.
- Đổi nguồn: tên và tác giả tự sửa đi theo sang nguồn mới, bìa lấy của nguồn mới. Xoá truyện thì xoá luôn; bản sao lưu cài đặt có kèm.
- Truyện đã sửa từ bản cũ chưa có dấu này: phải sửa lại một lần. Bản Android chưa đổi. Chưa thử trên iPhone.

## [1.3.1422] - 2026-12-24

### feat: popup Chi tiết sách ở Kệ, màn đọc và màn chi tiết

- Anh Bửu: "Tham khảo hình này, thêm popup chi tiết sách cho các màn hình reader, chi tiết, context menu ở tab kệ". Mockup đã duyệt: https://claude.ai/artifact/2c5Mzhb2eAdrkvEgXCA96R.
- Popup có bìa, tên và tác giả (bản hiển thị + bản gốc, nút chép từng dòng), tổng số chương, chương đã tải, URL nguồn, chương đang đọc kèm link (mở bằng trình duyệt trong app hoặc chép), nút "Xoá chương đã tải" có hỏi lại. Xoá chỉ bỏ bản tải; mục lục và tiến độ giữ nguyên.
- Lối vào: "nên hãy thế nút sửa thông tin bằng nút chi tiết" ⇒ nút ✎ ở sheet nhấn giữ thành nút ⓘ (Kệ, Lịch sử, Bộ sưu tập, Tìm trên kệ; lưới tuỳ chọn vẫn 2 hàng); hàng đầu ngăn kéo `…` của màn đọc chữ, màn đọc tranh và màn Chi tiết.
- Popup thay hẳn màn "Sửa thông tin truyện": bấm ✎ sửa tên gốc, tác giả gốc tại chỗ; chạm bìa mở popup "Đổi ảnh bìa" (chọn ảnh trong máy hoặc dán URL, "cần thêm bộ 3 copu, clear, paste vào ô nhập url cover" ⇒ dùng lại `TextFieldClipboardButtons`). Ảnh từ URL tải được rồi mới thay bìa cũ; bìa đang hiện ở mọi màn đổi ngay.
- Truyện nhập từ file không có link và nút xoá; phim / âm thanh dùng chữ tập / bài; diễn đàn, tin tức chỉ có tên, tác giả, URL. Truyện chưa lưu trên máy chỉ xem được.
- Giới hạn (có từ trước): mở màn Chi tiết của truyện có nguồn thì tên và tác giả lấy lại theo nguồn, đè bản tự sửa. Bản Android chưa đổi. Chưa thử trên iPhone.

## [1.3.1421] - 2026-12-24

### feat: đóng trình duyệt vẫn tải tiếp file, theo dõi và huỷ trong hub

- Anh Bửu: "nếu đang tải file trong trình duyệt mà bấm xong thì có bị dừng ko, nếu dừng thì hãy sửa lại cho nó ko dừng, thêm vào hub để theo dõi, cho phép huỷ". Trước đây có dừng: phiên tải thuộc về màn trình duyệt, đóng màn là huỷ mọi lượt và xoá file dở. Mockup đã duyệt: https://claude.ai/artifact/PF57YR34Ekf7oHPXApoier.
- `BrowserDownloadSession` thành phiên chung của app; mỗi lượt giữ webview nguồn tới khi tải xong (trang bị chặn phát tiếng). Đóng một tab cũng không dừng lượt tải của tab đó.
- Sheet hub › "Đang chạy" và màn Thông báo có dòng cho từng file: dung lượng, phần trăm, nút Huỷ. Lượt lỗi, kể cả lượt bị cắt vì tắt app, ở lại màn Thông báo chờ "Bỏ qua".
- Tải xong lúc trình duyệt đã đóng: truyện / truyện tranh / phim vẫn tự vào Kệ. Tiện ích, giọng vtts, bản sao lưu và loại file khác trước đây bị bỏ, nay chờ ở mục "Cần xem" của hub (`BrowserDownloadHeldStore`, nút Cài / Nhập / Thêm / Lưu và ×), nút hub nháy, có toast bấm được.
- Việc xử lý file tải xong chuyển từ modifier của trình duyệt sang `BrowserDownloadProcessor` (một bộ cho cả app). Trình duyệt còn mở thì vẫn hỏi ngay trên nó như trước.
- Dọn rác bỏ qua nhóm file tạm khi trình duyệt còn file đang tải hoặc đang chờ.
- Giới hạn: tắt hẳn app thì lượt đang tải và file đang chờ bị mất (có dòng báo); iOS có thể tạm dừng lượt tải khi app ở nền. Bản Android chưa đổi. Chưa thử trên iPhone.

## [1.3.1420] - 2026-12-24

### fix: phim nhúng trang theo cài đặt tự phát và tắt tiếng khi mở phim

- Anh Bửu: "nhúng vào tắt tiếng ban đầu ko hoạt động, hơn nữa còn lỗi ko tự phát". Hai cài đặt này trước chỉ tác động lên `AVPlayer`; trang nhúng chỉ được nạp rồi để đó, mà trang phát của QMHSEX tự đặt không tự phát và có tiếng.
- `VideoEmbedMediaScript` (mới) chạy ở mọi khung của trang nhúng: tự phát video chính, tắt tiếng từ đầu theo "Tắt tiếng khi mở phim". Bật lại bằng nút loa của trang hoặc phím âm lượng; sau đó app không tự tắt lại. Áp dụng cho cả feed video ngắn (nút loa của feed nay điều khiển được trang nhúng).
- Phim nhúng đang tắt tiếng không dừng TTS / nhạc, như phim thường. Phim nhúng mở lại lúc khởi động app thì dừng sẵn.
- Trang chỉ tạo video sau khi chạm thì vẫn phải chạm: app không bấm giả vào trang vì dễ mở quảng cáo.
- Đã chạy thử script trên Chromium với ArtPlayer; chưa thử trên iPhone. Bản Android chưa đổi.

## [1.3.1419] - 2026-12-24

### fix: nhãn tag của truyện hiện đủ chữ ở danh sách

- Anh Bửu: "cách hiển thị của app hiện tại chưa hợp lý, vùng quá ít, thậm chí hiển thị ko đủ 2 chữ". Bìa của hàng danh sách rộng 32–80pt (mặc định 50pt), nhãn `tag` nằm trong bìa nên "Hoàn Thành" cũng bị cắt.
- Hàng danh sách (Khám phá, Thể loại, khối `list` / `ranking` của `explore`, tìm trong một nguồn) và Gợi ý: nhãn chuyển từ bìa sang cột chữ (`ItemTagText`), chữ vàng đứng đầu mô tả ("Hoàn Thành · mô tả…"), hàng không cao thêm; Gợi ý không có mô tả nên nhãn nằm dưới tên. Anh Bửu chọn kiểu C trong mockup https://claude.ai/artifact/JKvjdmmFZ86N79exgPWDkG.
- Lưới, thẻ, banner, tìm mọi nguồn: nhãn vẫn trên bìa, dài thì xuống dòng thứ hai rồi mới cắt. Bản Android chưa đổi.
- Nhãn ở Gợi ý và tìm trong một nguồn (kiểu Danh sách) nay được dịch như tên truyện, trước hiện chữ gốc.

## [1.3.1418] - 2026-12-23

### perf: DongLao bớt CPU phần sinh giọng, không nạp lại mẫu giọng ở mỗi đoạn

- Anh Bửu: "anh muốn giảm cpu và nhiệt khi dùng donglaotts". Decoder đã chạy Core ML từ 1.3.1384; phần còn lại trên ggml là LM + flow head. Đo từng op thấy ba chỗ phí: mỗi đoạn chữ (≤180 ký tự) chạy lại mẫu giọng 41–62 khung qua cả LM; GELU gọi `erff` từng số một (~20% thời gian LM trên ARM); phép nhân ma trận q8 chưa dùng bố cục dotprod.
- Bản vá `Scripts/ci/donglao_patches/dtts-lm-energy.patch`: giữ mẫu giọng trong KV cache (đổi giọng mới tính lại), chép trọng số q8 của LM sang `CPU_REPACK` của ggml (thêm ~28 MB RAM), GELU bằng NEON. Số luồng, QoS, model, tốc độ đọc giữ nguyên.
- Đo trên runner CI Apple M1 ảo, 4 câu, 3 vòng xen kẽ, cùng cờ build iOS: CPU phần LM 3,4–4,8 → 1,8–2,3 ms mỗi khung 80 ms (trung vị 3,8 → 2,2, giảm ~40%). Chỉ là phần LM, chưa gồm decoder Core ML; chưa đo CPU / nhiệt trên iPhone.
- Tiếng: không trùng từng bit với bản trước (kích hoạt q8 đổi nấc làm tròn), nhưng độ lệch so model f16 ngang nhau (10 giọng × 4 câu, chênh trung bình ~0,25 dB) và độ dài câu như cũ (lệch tối đa 2 khung). Đổi giọng qua lại trên một engine ra đúng từng bit như engine mới.
- Log `[DongLao] Chunk` thêm `prefill_ms` để so trên máy. Chưa nghe thử trên iPhone.

## [1.3.1417] - 2026-12-23

### docs: cho Claude trên máy cloud tự cài codegraph và tự init

- `AGENTS.md` + skill `codegraph-setup`: máy cloud của Claude Code (`CLAUDE_CODE_REMOTE=true`) thiếu `codegraph` hoặc `.codegraph/` thì agent tự cài bản ghim 1.6.7 và chạy `codegraph init` (~20 giây), telemetry tắt. Trên máy của người dùng vẫn là người dùng chạy `init`. Không đổi code app.

## [1.3.1416] - 2026-12-23

### docs: giảm tài liệu AI phải đọc trước mỗi lần sửa code

- `rules.md` chỉ còn phần chung + mục lục; quy chuẩn từng phân hệ chuyển **nguyên văn** sang 12 file `Docs/CodeGraph/rules/*.md`, chỉ đọc mục khớp phần sắp sửa. Phần nói về `validate_links.py` / manifest (đã gỡ từ 1.3.477) dời sang `rules/retired.md`. Không xoá quy tắc nào.
- `.agents/AGENTS.md` gộp vào `AGENTS.md`, chỉ còn bảng trỏ. `.claude/rules/*` thêm dòng trỏ sang file quy chuẩn tương ứng, thêm `reader-ai.md` và `legado.md`.
- CHANGELOG không còn là tài liệu phải đọc; giới hạn hạ từ ~30 xuống 15 entry (vượt thì giữ 10), dời bằng `Scripts/archive_changelog.py` để không phải mở file archive.

## [1.3.1415] - 2026-12-23

### docs: viết lại skill extension_helper theo source engine tiện ích

- Anh Bửu: "extension-helper chưa chắc đúng đâu nhé, em đọc kỹ lại source rồi điều chỉnh skill lại cho hợp lý". Đối chiếu `ExtensionManager*`, `JSExecutor*`, các `*Bootstrap`, `JSDom`, `VideoSourceResolver` và tiện ích thật ở hai kho, sửa các chỗ skill cũ ghi sai: mẫu `chap.js` trả `.text()` làm mất xuống dòng (đổi sang `.html()`); lỗi trả `null` / `[]` giấu nguyên nhân (đổi sang `Response.error`); `detail.detail` là thông tin thêm chứ không phải URL; `genre` trỏ đường dẫn vào `search.js`; `regexp` ép `^https…$`; log xem bằng Xcode.
- Thêm phần thiếu: trang kế ở tham số thứ hai của `Response.success`, từ khoá chưa mã hoá URL, `config`, `load()`, loại audio / forum / news / tts / translate / name, explore, API `Html` / `fetch` / trình duyệt ẩn, bảng log + triệu chứng, chỗ bản Android còn lệch, danh sách soát trước khi giao.
- Hai bản `.agents/skills/` và `.claude/skills/` giống hệt nhau; `extensions-js.md` ghi luật sửa cả hai. Không đổi code app. Chưa viết thử tiện ích mới nào theo skill này trên máy.

## [1.3.1414] - 2026-12-23

### chore: thêm skill extension_helper vào .claude/skills

- Chép nguyên văn `.agents/skills/extension_helper/SKILL.md` sang `.claude/skills/extension_helper/` để Claude Code tự nạp skill viết / sửa tiện ích JavaScript (trước đó chỉ có ở thư mục `.agents/`). Bản trong `.agents/` giữ nguyên; sửa mẫu tiện ích thì sửa cả hai bản. Không đổi code app.

## [1.3.1413] - 2026-12-23

### fix: chuyển truyện mất nguồn chỉ báo thành công khi truyện đã ở nguồn mới, có danh sách kết quả ở hub

- Lỗi (anh Bửu: báo "thành công" mà truyện vẫn ở nguồn cũ, toast chung không biết truyện nào được, truyện nào lỗi). Đọc code thấy bốn chỗ sai, chưa có log để biết anh gặp chỗ nào: truyện bị giữ bản cũ vì chép chương lỗi vẫn đếm là "đã chuyển" (và báo lại ở mỗi lần mở app); chế độ Tự chuyển giấu hẳn truyện lỗi; báo xong trước khi xoá bản cũ; phiên nghe TTS còn giữ tiện ích cũ nên mở từ đĩa nghe vẫn ra nguồn cũ.
- Sau mỗi truyện, app đọc lại kho dữ liệu: đúng tiện ích mới, và bản cũ đã xoá (khi đi luồng Đổi nguồn) thì mới tính là đã chuyển (`MissingSourceRebindCoordinator+Verify`). Ghi lỗi khi gắn tại chỗ ⇒ trả giá trị cũ, Kệ không hiện nguồn mới giả.
- Sheet hub › "Cần xem" có ô kết quả ("2 truyện chưa chuyển được nguồn · Đã chuyển 5 truyện · Xem từng truyện"), chạm ô hoặc chạm toast mở trang "Kết quả chuyển nguồn": từng truyện, truyện lỗi đứng trước kèm lý do; danh sách còn nguyên sau khi mở lại app, × để xoá. Có lỗi mới ⇒ nút hub nháy tới khi xem. Tự chuyển gặp lại cùng một lỗi của cùng truyện ở lần mở app sau thì không toast lại.
- Chương đã tải mà file hỏng / mất không còn giữ truyện cũ lại (giữ cũng không đọc được), chương đó tải lại ở nguồn mới; chỉ lỗi lúc ghi mới giữ truyện cũ. Áp cho cả nút Đổi nguồn thường, toast ghi thêm số chương hỏng.
- Đang nghe truyện vừa được gắn lại nguồn tại chỗ ⇒ phiên nghe nhận tiện ích mới, không ngắt tiếng (`TTSManager.adoptReboundSource`).
- Chưa build trên macOS — chờ CI; chưa thử trên máy.

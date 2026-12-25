# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1433] - 2026-12-25

### fix: bảng lệnh nhanh của Trợ lý AI che ô nhập

- Gõ "/" thì bảng lệnh nhanh rơi xuống che ô nhập và chui dưới bàn phím. Bảng giờ neo đáy vào đỉnh khung nhập nên hiện đủ 3 lệnh ở phía trên, ô đang gõ luôn thấy.

## [1.3.1432] - 2026-12-25

### ci: script theo dõi build và tự chạy lại khi thiếu máy macOS

- `Scripts/ci/watch_ci.sh` chờ lượt build của một commit rồi in một kết quả ngắn: xanh, đỏ kèm dòng lỗi, chưa xong, hoặc thiếu máy.
- Workflow `rerun-no-runner.yml` tự chạy lại lượt bị huỷ vì GitHub không cấp được máy, tối đa 2 lần; bỏ qua lượt lỗi code, lượt tự huỷ và lượt đã có bản push mới hơn. Không đổi code app.

## [1.3.1431] - 2026-12-25

### fix: lệnh nhanh trong Trợ lý AI thiếu dòng nhận lệnh

- 1.3.1427 gọi `quickCommand` mà thiếu dòng nhận lệnh trong `sendUserMessage` nên CI không biên dịch được. Thêm lại; lệnh nhanh cũng chạy được khi provider chưa có model.

## [1.3.1430] - 2026-12-25

### docs: rút gọn tài liệu phải đọc trước khi sửa code

- `AGENTS.md` 27 KB còn 12 KB, `rules.md` 43 KB còn 11 KB; thêm trần dung lượng và luật chỉ ghi thêm khi có bẫy hoặc quy tắc mới.
- Quy tắc phân hệ chuyển sang `rules/ui.md`, `rules/reader.md`, `rules/tts-playback.md`, `rules/extensions.md`, `.claude/rules/app-data.md`, `.claude/rules/diagnostics.md`.
- Bỏ phần mô tả code (cây thư mục, mô tả xoay vòng file log cũ) và mục lục kiểu nhật ký. Không đổi code app.

## [1.3.1429] - 2026-12-25

### feat: trí nhớ truyện của AI có câu trích và chương

- Màn **Trí nhớ AI** đổi từ ba ô chữ tự do sang danh sách mục: Nhân vật, Quan hệ, Bí ẩn, Ghi chú. Có hàng lọc kèm số lượng, thêm / sửa / xoá từng mục; tab "Trí nhớ tổng" giữ như cũ. Chữ đã viết ở bản cũ chuyển thành mục "Ghi chú".
- AI (provider dùng API key) tự ghi trí nhớ qua công cụ `remember`, chỉ khi câu trích có nguyên văn trong chương đã tải và chương đó không nằm sau chỗ đang đọc. Mục AI ghi hiện câu trích và "Chương N, mở xem" để nhảy tới chương. Manual / Plan hiện thẻ duyệt, Bypass ghi luôn.
- Mục của chương sau chỗ đang đọc không đưa vào câu hỏi, nên đọc lại từ đầu không bị lộ.
- `BookAIMemoryStore.update` khoá trọn đọc – sửa – ghi; file cũ đọc lỗi thì báo lỗi, không ghi đè bằng bản rỗng.

## [1.3.1428] - 2026-12-25

### feat: AI tự tra truyện, từ điển và đề xuất Name

- Mockup đã duyệt: https://claude.ai/artifact/U9viMyBdByhESrX6iEvsWL (khung 4). Với provider dùng API key và model hỗ trợ gọi công cụ, AI tự xem mục lục, đọc chương đã tải, tìm trong truyện, tra từ điển và dịch QT trước khi trả lời; từng bước hiện ngay trên câu trả lời, có nút "Mở chương N".
- AI đề xuất thêm Name, VietPhrase hoặc dấu trang bằng thẻ duyệt, kèm bằng chứng do app tự tra (đang dịch là gì, thấy ở chương nào). Manual hỏi từng mục, Plan duyệt cả nhóm, Bypass ghi luôn.
- AI chỉ xem tới hết chương đang đọc, trừ chương được nhắc thẳng trong câu hỏi.
- Gemini Web, ChatGPT Web và Chế độ AI vẫn chat như cũ. Model không hỗ trợ công cụ thì tự chuyển về chat thường.
- Chưa thử trên iPhone.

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

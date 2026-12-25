# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1439] - 2026-12-25

### docs: ghi bẫy hai nút quay lại vào quy chuẩn giao diện

- Anh Bửu: "lỗi 2 back dễ bị lắm nhé, nhớ chú ý". Thêm một dòng bẫy vào `.claude/rules/ui-conventions.md`; không đổi code app.

## [1.3.1438] - 2026-12-25

### fix: nhãn nguồn của truyện nhập từ file ở trang chi tiết ghi Local

- Anh Bửu: truyện nhập từ file "để local chứ". Nhãn nguồn ở trang Chi tiết ghi "Local", giống nhãn ở Kệ và mục lục (trước ghi "Nhập từ file").

## [1.3.1437] - 2026-12-25

### fix: nhãn nguồn ở trang chi tiết chỉ hiện tên tiện ích, bỏ nút quay lại thừa ở chi tiết mở từ màn xem phim

- Anh Bửu: "luôn hiển thị tên ext nhé, không xác định đc thì hiển thị không xác định", "chỉ hiển thị tên ext thôi, ko cần url". Nhãn nguồn ở mọi trang Chi tiết tra theo mã tiện ích của truyện: tên tiện ích; tiện ích đã gỡ thêm "(đã gỡ)"; truyện từ file ghi "Nhập từ file"; còn lại "Không xác định".
- Trang Chi tiết mở từ đề xuất trong màn xem phim: bỏ kiểu thanh `.editor` ở trang gốc, nơi nghi làm nút quay lại hiện thành hai.

## [1.3.1436] - 2026-12-25

### fix: nhãn nguồn ở trang chi tiết và dòng tìm của Trợ lý AI ghi đúng tên tiện ích

- Anh Bửu: "phải đúng tên ext chứ". Nhãn nguồn ở trang Chi tiết trước chỉ hiện tên miền, trùng với tên một tiện ích đã gỡ nên tưởng truyện mở bằng tiện ích đó. Nay hiện tên tiện ích đang mở truyện kèm tên miền, ví dụ "STV App · 14.225.254.182".
- Dòng tìm của Trợ lý AI ghi tên tiện ích có kết quả thay cho số tiện ích.

## [1.3.1435] - 2026-12-25

### fix: Trang chi tiết mở từ kết quả tìm của Trợ lý AI chỉ còn một nút quay lại

- Anh Bửu: "tìm xong bấm vào truyện ra trang chi tiết thì trang chi tiết bị lỗi hiển thị 2 nút back".
- Trang Chi tiết nay đẩy vào trong chính màn Trợ lý AI như các màn khác, chỉ còn nút quay lại của hệ thống; trước đó mở bằng trang riêng có nút quay lại tự dựng. Quay lại vẫn về đúng cuộc chat.

## [1.3.1434] - 2026-12-25

### feat: Trợ lý AI dùng được tiện ích: tải chương, tìm truyện, đọc bài, dịch, lấy name

- Trợ lý AI (provider dùng API key) gọi được tiện ích đã cài. Với truyện đang đọc: tải chương theo yêu cầu (tới 20 chương tải ngay, nhiều hơn vào hàng đợi), tự tải chương còn thiếu để trả lời (tối đa 5 chương mỗi câu hỏi), kiểm tra chương mới, xem giới thiệu và bình luận trên nguồn.
- Với tiện ích khác: tìm truyện / phim / âm thanh / bài viết và bấm link trong câu trả lời để mở, đọc tạm chương truyện chữ khi nguồn đang đọc lỗi (không ghi vào truyện), đọc bài diễn đàn / tin tức, dịch thử một đoạn, lấy bộ name rồi đề xuất từng tên.
- Manual và Plan hiện thẻ trước khi tải theo yêu cầu, Bypass tải luôn. Tối đa 5 tiện ích mỗi câu hỏi, tiện ích NSFW chỉ dùng khi gọi đúng tên. Nhờ "tải chương N" không mở khoá cho AI đọc chương đó.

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

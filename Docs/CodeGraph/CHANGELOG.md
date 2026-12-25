# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1445] - 2026-12-25

### fix: màn cấu hình tiện ích công cụ không tự đóng khi TTS chuyển đoạn

- Anh Bửu: "Lỗi mở cấu hình tiện ích công cụ mà mỗi lần chuyển đoạn đọc tts thì bị tự tắt".
- Nguyên nhân (đọc code, chưa có log máy): TTS sang đoạn ngoài màn hình ⇒ Reader dưới màn AI ghi `scrollTarget` và vẽ lại ⇒ SwiftUI dựng lại sheet lồng (Reader, màn AI, Công cụ AI, Cấu hình), như lỗi đăng nhập Gemini Web 1.3.512.
- Màn AI đang che thì Reader không tự cuộn theo TTS; đóng màn AI thì cuộn tới đoạn đang nghe.
- `ExtensionConfigSheetHost` (mới): màn Cấu hình mở từ Công cụ AI là sheet UIKit riêng, trạng thái giữ ở gốc màn AI.
- Chưa thử trên máy.

## [1.3.1444] - 2026-12-25

### feat: Trợ lý AI xem được mọi chương, kể cả chương chưa đọc

- Anh Bửu: "Bỏ hạn chế với các chương chưa đọc ở ai cho anh". Đang ở chương 387, nhờ AI lọc name chương 388 đến 392 thì AI từ chối dù đã cho phép.
- AI nay đọc, tìm, xem tên chương, đề xuất sửa từ, đánh dấu trang và ghi trí nhớ với **mọi chương**; bản ở nguồn khác cũng vậy. Gỡ `AIReadingScope`; bỏ lời dặn AI không kể trước. AI vẫn biết chỗ đang đọc để hiểu "chương này", "chương sau".
- Trí nhớ của chương sau chỗ đang đọc không còn bị giấu khỏi AI. AI được báo rằng lời từ chối cũ trong đoạn chat không còn đúng.
- Giữ nguyên: tự tải tối đa 5 chương mỗi câu hỏi, tiện ích NSFW chỉ khi gọi đúng tên, công cụ bằng tiện ích không nhận chương sau chỗ đang đọc.

## [1.3.1443] - 2026-12-25

### fix: màn Trợ lý AI và Từ điển truyện có nền đặc, không lộ màn phía sau

- Anh Bửu: mở màn khác từ Trợ lý AI thì màn AI bị trong suốt, thấy trang đọc phía sau. Hai màn tự vẽ nền đặc phủ kín (`opaqueScreenBackground`), như Lọc name local ở 1.3.1204.
- Nguyên nhân iOS bỏ nền mặc định **chưa xác nhận**; bản này chỉ chặn việc lộ màn phía sau.

## [1.3.1442] - 2026-12-25

### fix: Công cụ AI hiện đúng model của đoạn chat, đóng Cài đặt AI không đổi provider đang chọn

- Anh Bửu: chọn API khác trong đoạn chat mà trang Công cụ AI vẫn báo đang dùng ChatGPT Web. Trang này đọc provider mặc định; nay đọc provider và model đang chọn trong đoạn chat.
- Đóng Cài đặt AI không còn đưa đoạn chat về provider mặc định, trừ khi vừa đổi provider mặc định hoặc provider đang chọn đã bị xoá.

## [1.3.1441] - 2026-12-25

### feat: Trợ lý AI dùng được công cụ viết bằng tiện ích

- Anh Bửu duyệt thiết kế và mockup: tiện ích loại "Công cụ AI" (`type: "tool"`) khai công cụ trong `plugin.json`, Trợ lý AI gọi được ngay, thêm công cụ mới không phải sửa app.
- Trang "Công cụ AI" (menu … của Trợ lý AI, Cấu hình AI): bật tắt từng tiện ích, xem model có gọi được công cụ không, cài thêm từ kho. Màn cấu hình tiện ích công cụ có bật tắt từng công cụ, từng quyền và Chạy thử.
- Khung chat hiện ảnh, bảng, truyện mở được, nguồn từ web, thẻ xác minh khi trang đòi captcha. Link tìm được khớp tiện ích truyện đã cài thì mở thẳng trang chi tiết.
- Câu trả lời đã dùng công cụ tiện ích thì mọi đề xuất sửa dữ liệu đều chờ duyệt, kể cả ở Bypass.
- Mô tả `search_extensions` ghi rõ chỉ tìm theo tên truyện.

## [1.3.1440] - 2026-12-25

### fix: bỏ nút quay lại thừa ở hai trang mở từ màn kiểm tra trong sheet hub

- Anh Bửu duyệt sửa nốt hai trang: kết quả một tiện ích (Kiểm tra tiện ích) và "Gỡ lỗi từng bước" (Kiểm tra nguồn Legado), khi mở từ sheet hub, nhận cả nút ‹ của sheet hub (`sheetPageBack`) lẫn nút hệ thống. Nay chỉ còn nút hệ thống.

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

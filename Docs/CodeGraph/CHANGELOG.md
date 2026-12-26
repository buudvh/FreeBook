# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1451] - 2026-12-26

### feat: thuyết minh phim bằng giọng offline

- Anh Bửu chọn và duyệt mockup https://claude.ai/artifact/F2UVuEmare1hQSqWiJpz9u (2026-12-26).
- Ngăn kéo `⋯` của phim có mục "Thuyết minh" khi phim phát bằng trình phát của app và có phụ đề rời. Chưa làm cho phụ đề cứng và trang nhúng.
- Sheet "Thuyết minh": trình đọc, giọng, âm lượng giọng, tiếng phim khi đang đọc (mặc định 30%), ẩn chữ phụ đề.
- Tổng hợp trước 20 giây; câu dài đọc nhanh hơn tối đa 1.6x; câu trễ quá 2 giây thì bỏ. Im khi phim dừng, tắt tiếng hoặc TTS truyện đang đọc.
- Chưa chọn giọng thì lấy giọng của trình đọc nếu là giọng offline.

## [1.3.1450] - 2026-12-26

### feat: "Trước đó có gì?" tóm tắt trước khi đọc tiếp

- Anh Bửu chọn và duyệt mockup https://claude.ai/artifact/F2UVuEmare1hQSqWiJpz9u (2026-12-26).
- Mở lại truyện đã bỏ từ 7 ngày: thẻ gợi ý ở đáy Reader. Lúc nào cũng mở được từ menu `…` của Reader và ô "Tóm tắt" của sheet tuỳ chọn truyện ở Kệ.
- AI chỉ chạy khi bấm nút. Nó nhận 10 chương đã tải ngay trước chương đang đọc và các mục trí nhớ AI thuộc chương trước đó; mục trí nhớ không ghi chương thì bỏ. Trợ lý AI vẫn xem mọi chương như cũ.
- Kết quả: "Vừa xảy ra", "Người cần nhớ", "Còn bỏ ngỏ", kèm link chương; giữ trong phiên app, có nút tạo lại.
- Provider web nhận câu hỏi ngắn nên mỗi chương chỉ đưa đoạn đầu và cuối.

## [1.3.1449] - 2026-12-26

### feat: nhạc nền khi nghe truyện bằng TTS

- Anh Bửu chọn và duyệt mockup https://claude.ai/artifact/F2UVuEmare1hQSqWiJpz9u (2026-12-26).
- Sheet nghe truyện có nút "Nhạc nền": bốn tiếng đóng sẵn (mưa, sóng, lửa trại, gió rừng, 4 MB), thêm được file nhạc của mình, chỉnh âm lượng (mặc định 25%), nhỏ dần trong phút cuối của hẹn giờ theo phút, dừng cùng lúc tạm dừng đọc, chỉ dùng cho một truyện.
- Bốn tiếng do `Scripts/generate_background_sounds.py` tổng hợp, không dùng bản thu của ai. Sửa tiếng thì sửa script rồi chạy lại.
- `TTSMusicPlayer` chỉ nghe trạng thái TTS, không chen vào đường phát và không tự bật / tắt phiên âm thanh.
- File thêm vào nằm ở `FreeBook/TTS/Music`, không vào bản sao lưu. Chưa nghe thử trên máy.

## [1.3.1448] - 2026-12-26

### feat: thống kê giờ đọc và giờ nghe

- Anh Bửu chọn và duyệt mockup https://claude.ai/artifact/F2UVuEmare1hQSqWiJpz9u (2026-12-26).
- Cài đặt › Thư Viện › Thống kê: tổng giờ và chuỗi ngày liên tục, biểu đồ cột đọc / nghe theo tuần, tháng, năm, tất cả; 10 truyện nhiều giờ nhất. Truyện NSFW ẩn khi tắt công tắc NSFW.
- `ReadingStatsTracker` nhìn trạng thái 10 giây một lần: đang phát TTS / âm thanh ⇒ nghe, không thì màn đọc đang hiện và có chạm trong 2 phút ⇒ đọc. Phim không đếm.
- Tiện ích không lưu lịch sử: chỉ cộng vào tổng giờ, không ghi truyện nào.
- Dữ liệu `reading_stats/<yyyy-MM>.json`, theo sao lưu (`library/reading_stats.json`), dồn sang truyện mới khi đổi nguồn, giữ lại khi xoá truyện.

## [1.3.1447] - 2026-12-26

### feat: khoá app và nội dung NSFW bằng Face ID

- Anh Bửu chọn và duyệt mockup https://claude.ai/artifact/F2UVuEmare1hQSqWiJpz9u (2026-12-26).
- Cài đặt › Chung › Khoá app (`Views/AppLock/`, `Services/AppLock/`): "Khoá cả app" hỏi khi mở app và khi rời app quá thời gian chọn (ngay, 1, 5, 15 phút); "Khoá nội dung nhạy cảm" hỏi khi bật công tắc NSFW ở mọi chỗ; "Che màn khi chuyển app". Mặc định tắt cả hai khoá. Bật hay tắt khoá đều phải xác thực.
- Màn khoá là một cửa sổ trên cùng (`AppLockWindow`, trên cả toast): TTS, nhạc, tải truyện không bị dừng.
- Khác mockup: một nút "Mở khoá" thay hai nút. iOS tự chuyển sang mật mã máy khi Face ID không nhận, không có cách mở thẳng ô mật mã.
- Nút mới bật công tắc NSFW phải đi qua `AppLockNsfwGate`.
- Chưa thử trên máy, gồm Face ID trong LiveContainer.

## [1.3.1446] - 2026-12-26

### feat: thêm từ cho token tùy chọn bằng màn nhiều dòng như VP / Name

- Anh Bửu: "Sửa phần thêm từ của danh sách từ của token tự thêm dạng giống thêm từ của vp/name".
- Nút + ở danh sách từ của `<@tên>` mở màn "Thêm từ mới" (`DictEntrySheet`), mỗi dòng `Từ gốc=Nghĩa`, lưu một lần. Từ đã có thì ghi đè nghĩa (trước báo trùng), từ mới đứng đầu danh sách, dòng sai luật bị bỏ qua và báo số.
- Không dòng nào lưu được thì màn giữ nguyên, báo lỗi đỏ (`onSaveText`). Chạm một từ vẫn mở màn Sửa từ như cũ.
- Chưa thử trên máy.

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

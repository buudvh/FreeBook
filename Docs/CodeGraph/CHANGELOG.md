# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1454] - 2026-12-27

### fix: gỡ các sheet lồng còn lại dễ tự đóng (trình duyệt, Legado, thay thế TTS)

- Anh Bửu chọn "Cả 3 đợt" sau bản rà soát https://claude.ai/artifact/TuVuEN4Ky6YJwNkoJNQuBg; giao diện giữ nguyên.
- Trình duyệt: Dịch QT ⇒ Tra từ điển, cờ giữ ở `BrowserContextActions`.
- Gỡ lỗi nguồn Legado: "Xem HTML trang" trình bày ở gốc trang, không ở từng thẻ.
- Cài đặt TTS ⇒ Thay thế ký tự: sheet trang lớn trình bày bằng UIKit.
- Khám phá: "Nhập truyện" từ Cấu hình tiện ích chạy khi sheet đã đóng xong, bỏ chờ cứng 0,35 giây.
- Reader và truyện tranh: đang bị màn toàn màn (từ điển, AI, lọc name) che thì hoãn dịch lại tới lúc đóng.

## [1.3.1453] - 2026-12-27

### fix: sheet màn xem phim không tự đóng khi xoay ngang hay sang phim khác

- Mọi sheet của phần dưới khung phim (Tất cả tập, Tải, Đổi nguồn, Chia sẻ, Bình luận, Thông tin, Bộ sưu tập, Playlist) trình bày ở gốc `VideoPlayerScreen`, cờ ở `VideoWatchRoutes`; chỉ một sheet một lúc.
- Đóng "Tất cả tập" lúc đang chuẩn bị tải thì không bật sheet tải nữa.
- Mở Từ điển truyện trên màn phim không còn làm phim thu vào hub và huỷ lượt đang tải; trên truyện tranh không còn dừng màn đọc (`CoveredScreenLease`).
- Xuất nhiều bản gần nhau: bảng chia sẻ hiện lần lượt, không mất bản sau.

## [1.3.1452] - 2026-12-27

### fix: sheet con không tự đóng khi màn bên dưới vẽ lại

- Cờ sheet con giữ ngoài sheet cha: rule của truyện (Cài đặt trình đọc, Cài đặt dịch truyện tranh), các màn con của panel Dịch truyện tranh / diễn đàn, Thêm công cụ tra cứu.
- Reader đang bị sheet che thì không nhảy chương / cuộn theo TTS; đóng xong đuổi kịp một lần.
- Trợ lý AI: Cài đặt AI, Công cụ AI, duyệt tên trình bày bằng UIKit (`GlassLargePremeasuredSheet`); bảng "Load từ API" mở từ gốc trang.
- Cấu hình tiện ích: mọi chỗ mở cùng một đường UIKit; trình sửa script không nạp lại đè chữ đang sửa.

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

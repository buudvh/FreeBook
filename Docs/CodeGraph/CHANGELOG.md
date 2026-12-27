# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1457] - 2026-12-27

### fix: tiện ích chia sẻ biên dịch được với API dành cho extension

- Xcode buộc extension bật `APPLICATION_EXTENSION_API_ONLY`; chỗ mở app gọi `UIApplication` qua selector lúc chạy.

## [1.3.1456] - 2026-12-27

### feat: nhận link và file từ bảng Chia sẻ của app khác

- Anh Bửu 2026-12-27: "A muốn thêm chức năng để app ngoài chia sẻ file link cho app"; duyệt cách làm, thêm "bắt ngoại lệ để những chức năng mới ko ảnh hưởng đến live container".
- Link web: một tiện ích khớp thì mở truyện, nhiều thì hỏi, không có thì mở trình duyệt trong app. Màn mới chồng lên màn đang xem.
- File truyện, truyện tranh, phim: tự vào Kệ. Zip tiện ích, giọng `.vtts`, bản sao lưu: hỏi trước. Loại khác: báo chưa hỗ trợ.
- App đang nạp hoặc đang khoá thì giữ lại, vào được app mới xử lý. Mở app bằng link thì không tự mở lại truyện đọc dở.
- Tiện ích chia sẻ (target `FreeBookShareExtension`) mở app bằng `tangcongcac://`; iOS không cho mở thì cất lượt chia sẻ vào App Group, app xử lý lúc mở kế tiếp. Tên nhóm đọc từ hồ sơ ký; LiveContainer không có hồ sơ thì bỏ qua phần này, link và file LiveContainer gửi thẳng vẫn nhận.
- Chưa thử trên máy.

## [1.3.1455] - 2026-12-27

### feat: giữ NSFW khi rời app, mở khoá để xem tiếp

- Anh Bửu 2026-12-27: "Nếu người dùng ra ngoài app trở về, đừng có tự thoát nfsw như cũ mà hãy để màn che màn hình khi chuyển app", "quét đúng khuôn mặt thì mở ra(giữ nguyên ko thoát)", "Cho chế độ mới này 1 công tắt"; duyệt cách làm và nút thoát trên màn che.
- Cài đặt › Chung › Khoá app có công tắc "Giữ NSFW khi rời app" (mặc định tắt, cần "Khoá nội dung nhạy cảm"). Rời app lúc đang bật NSFW: khoá ngay, giữ bộ lọc Kệ, công tắc NSFW và màn đang xem; phim không bị thu vào hub.
- Màn khoá có nút "Thoát NSFW", không cần xác thực. "Khoá cả app" cũng tới hạn thì vẫn phải mở khoá đó; mở khoá một lần cho cả hai.
- Tắt công tắc thì như cũ. Tắt hẳn app rồi mở lại: NSFW vẫn tự tắt.
- Chưa thử trên máy.

## [1.3.1454] - 2026-12-27

### feat: bấm đọc từ màn tìm trong Kệ thì thoát tìm kiếm rồi mở màn đọc

- Anh Bửu 2026-12-27: "bấm đọc truyện từ màn tìm kiếm trong kệ thì nhớ thoát tìm kiếm rồi mở reader nhé", chọn "Duyệt, thoát hẳn tìm kiếm".
- Chạm kết quả hoặc "Đọc tiếp" của sheet nhấn giữ: màn tìm đóng xong thì Kệ mở màn đọc, đọc xong quay ra là Kệ. Mở Chi tiết từ kết quả tìm vẫn giữ kết quả.

## [1.3.1453] - 2026-12-27

### fix: tìm truyện bằng tên tiếng Việt sau khi khôi phục sao lưu

- Anh Bửu 2026-12-27: "Vì sao đồng bộ xong tìm truyện bằng tiếng việt ko tìm được nữa", duyệt cách sửa và thêm "khi khởi động app thì tự check các truyện tiếng việt chưa có thuộc tính tiêu đề và tác giả được dịch dịch lại lưu vào".
- Nguyên nhân: khôi phục thêm truyện trước từ điển; máy chưa có từ điển thì `titleTrans` / `authorTrans` bị lưu thành chữ Hán, còn lượt điền lúc mở app chỉ xét cột trống.
- Từ điển chưa nạp thì để trống hai cột. Khôi phục xong từ điển và cài đặt thì tính lại cho mọi truyện trong bản sao lưu.
- Mỗi lần mở app, và khi từ điển vừa được tải / nhập, truyện còn trống hoặc còn chữ Hán ở hai cột được dịch lại rồi lưu.

## [1.3.1452] - 2026-12-27

### refactor: bỏ chức năng "Trước đó có gì?"

- Anh Bửu 2026-12-27: "Bỏ trước đó có gì choa", chọn "Bỏ hẳn cả hai chỗ".
- Gỡ mục trong menu `…` của Reader, thẻ gợi ý khi mở lại truyện bỏ lâu, ô "Tóm tắt" ở Kệ và toàn bộ code riêng. Kết quả chỉ nằm trong bộ nhớ nên không có dữ liệu cũ phải dọn.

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

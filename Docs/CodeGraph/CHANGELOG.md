# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1463] - 2026-12-27

### feat: bản sao lưu giữ giọng clone và giọng vtts tự nhập

- **Bản sao lưu luôn kèm giọng clone VieNeu Nano, VieNeu Turbo, DongLao và giọng `.vtts` tự nhập** (`BackupVoiceArchiver`, mục `voices/`). Model và giọng tải lại được thì không gói. Mẫu thu âm WAV nén sang AAC; mẫu trên 3 MB thì bỏ mẫu, vẫn giữ giọng.
- Khôi phục là gộp, giữ nguyên id (`BackupVoiceRestorer`): giọng đã có thì bỏ qua, trùng tên thì thêm số; giọng `.vtts` phải nạp thử được mới nhận.
- Dấu vân tay sao lưu tự động tính cả giọng (`formatVersion` 5).
- Trợ giúp màn Sao lưu nói đúng: khoá API của Trợ lý AI có nằm trong bản sao lưu.

## [1.3.1462] - 2026-12-27

### fix: chia sẻ được video từ app Ảnh sang app

- Anh Bửu 2026-12-27: "Nhưng video ko hiển thị", "Từ ảnh".
- Tiện ích chia sẻ nhận thêm video, mỗi lần một video; chép theo file nên video lớn không tốn bộ nhớ. Sách và các file khác vẫn đi đường cũ để app không hiện hai lần.
- Tên App Group đọc được cả khi công cụ ký không đặt hồ sơ trong tiện ích.
- Chưa thử trên máy.

## [1.3.1461] - 2026-12-27

### fix: CI đăng được bản cài khi main đổi file cấu hình lúc đang build

- Bản 1.3.1457 và 1.3.1458 build xanh nhưng không lên trang tải và `apps.json`: tạo release bị HTTP 403. Suy ra do main đổi file trong `.github/` lúc hai bản đang build (GitHub đòi quyền `workflows` khi gắn release vào commit như vậy).
- Bị 403 thì gắn release vào đầu `main`, ghi commit thật vào ghi chú. Vẫn không đăng được thì tin Telegram có dòng cảnh báo.
- Anh Bửu duyệt 2026-12-27.

## [1.3.1460] - 2026-12-27

### feat: hiện thư mục Documents trong app Tệp, chuyển bản sao lưu ra đó

- Anh Bửu 2026-12-27: "Có dữ liệu nào nên chuyển ra document ko", duyệt hai việc: hiện Documents trong app Tệp và chuyển bản sao lưu ra đó.
- App Tệp › Trên iPhone › Tàng Công Các có `Exports` (file xuất) và `Backups` (bản sao lưu). Dữ liệu khác vẫn ở vùng riêng của app.
- Bản sao lưu cũ tự chuyển sang `Documents/Backups/` ở lần đầu dùng tới; trùng tên thì thêm hậu tố, lỗi thì giữ ở chỗ cũ, vẫn hiện trong danh sách và lần sau thử lại (`BackupFolder`).
- Chọn hoặc chạm một bản sao lưu nằm sẵn trong thư mục đó thì không nhập thêm bản trùng.

## [1.3.1459] - 2026-12-27

### feat: 77 nhạc nền tải về khi cần, ghi công nguồn dữ liệu

- Anh Bửu 2026-12-27: "Cho nhạc lên data đi, cần thì tải về, tìm thêm vào loại nhạc nền nghe truyện nữa bỏ lên hf đi"; duyệt mockup https://claude.ai/artifact/TfwL2HTkzbPREhki5JA7hZ và chọn lấy hết 77 tiếng. "Nhớ cập nhật readme ghi công đủ nhé", "các dữ liệu khác hf cũng phải ghi công giúp a".
- Bỏ 4 file nhạc đóng trong app (~3,9 MB). Tiếng nền nằm ở `tts/music/` của kho dữ liệu, bấm ô nào tải ô đó (~0,6 MB), kiểm sha256, lần sau nghe không cần mạng. Nhấn giữ ô đã tải để xoá.
- Màn Nhạc nền chia nhóm: Đã tải, Cổ trang, Hiện đại, Cảm xúc, Thiên nhiên, Việt Nam, Trong nhà, File của tôi. Thêm trang "Nguồn nhạc và giấy phép".
- Mưa, sóng, lửa, gió đang chọn đổi sang bản thu thật cùng loại, giữ âm lượng và tuỳ chọn; chưa có trên máy thì tự tải lúc bắt đầu đọc.
- README có mục Ghi công cho mọi dữ liệu tải về; kho dữ liệu có README nguồn gốc từng thư mục (`Docs/HuggingFace/`). Giọng NghiTTS lấy từ GitHub nghimestudio/nghitts (anh Bửu xác nhận, Apache-2.0). Nguồn của VietPhrase, âm Hán Việt, đại từ chưa xác định được.
- Chưa thử trên máy.

## [1.3.1458] - 2026-12-27

### feat: hiện tiến độ ở màn khoá và trung tâm thông báo

- Anh Bửu 2026-12-27: "a muốn thêm các thông báo dạng tiến độ ra trung tâm thông báo của apple, như bắt ngoại lệ để những chức năng mới ko ảnh hưởng đến live container nhé", "Mỗi việc mỗi thẻ thì sao"; duyệt mockup, rồi đổi nút trên thẻ: "Cho nút dừng có dừng đi".
- Mỗi việc ở mục "Đang chạy" của hub có một thẻ do iOS 26 vẽ (`BGContinuedProcessingTask`), kèm quyền chạy tiếp khi rời app. Bấm dừng trên thẻ là huỷ việc (tải, xuất, tải giọng, file từ trình duyệt) và ghi một dòng ở màn Thông báo; iOS tự thu thẻ lại lúc app ở nền cũng vậy vì không phân biệt được. Sao lưu, khôi phục, nhập truyện, gộp VietPhrase, phiên âm lại chỉ mất thẻ.
- Việc tới lượt khi app ở nền dùng lại thẻ của việc vừa xong, vì iOS chỉ cho mở thẻ lúc app đang hiện.
- Truyện NSFW ẩn tên; bật "Khoá cả app" thì ẩn mọi tên.
- iOS cũ hơn 26, hoặc iOS từ chối (LiveContainer): bỏ qua, app chạy như cũ.
- Chưa thử trên máy.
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

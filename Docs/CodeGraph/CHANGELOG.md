# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1469] - 2026-12-30

### feat: icon khoá ở từng dòng chương trong mục lục

- Anh Bửu 2026-12-30: "nếu chữ quá dài thì biểu tượng ko thấy, a muốn hiển thị icon trên hàng mỗi chương" (duyệt mockup và logic cùng ngày).
- App đọc cờ `lock` / `pay` của script `toc` (truyện chữ, truyện tranh): ổ khoá cam = đang khoá, chìa khoá xám = trả phí đã mở khoá. Chỉ có `pay` thì coi là khoá. Icon có ở mục lục Reader, Chi tiết, truyện tranh và sheet nghe.
- Chương có cờ thì bỏ ký hiệu khoá tiện ích ghép ở cuối tên. Truyện đã lưu cần cập nhật mục lục một lần.
- Tải cả truyện bỏ qua chương đang khoá chưa có trên máy; tải lẻ và xuất file giữ như cũ.
- Cập nhật mục lục mà chương không đổi thứ tự thì Reader giữ nguyên chỗ đang đọc, trước đây nhảy về đầu chương.
- Chưa thử trên máy.

## [1.3.1468] - 2026-12-29

### fix: DongLao dùng Core ML từ đoạn đầu, không báo nhầm nhiều partition

- Anh Bửu 2026-12-29: "CoreML ko hoạt động qua nhiều đoạn tts", "Đọc lâu thì có đổi qua coreml lại". Log 1.3.1467: "graph bị cắt 8 partition" (24/12 là 2) dù gói Core ML không đổi.
- Cache Core ML đặt tên theo đường dẫn thư mục app: đường dẫn đổi là biên dịch lại, bản cũ nằm lại và bị đếm thành partition. Nay đặt tên theo nội dung gói, chỉ đếm bản đang dùng, xoá các bản cũ (~46 MB mỗi bản) ở lần biên dịch đầu.
- Bản đã kiểm còn nguyên thì nạp ngay trước đoạn đầu, kể cả khi khoá màn; trước đây lượt kiểm gói chạy song song làm các đoạn đó lui về ggml.
- Lần đầu mở bản này vẫn biên dịch lại một lần khi app ở tiền cảnh. Chưa thử trên máy.

## [1.3.1467] - 2026-12-29

### fix: bảng Dịch tự đóng sau khi lưu nghĩa cụm có khoảng trắng, ký tự ẩn

- Anh Bửu 2026-12-29: "Bị lỗi bấm cập nhật mãi vào màn hình vẫn ko thay đổi gì, a kiểm tra có lưu rồi".
- Cụm chọn dính khoảng trắng / ký tự ẩn ở hai đầu khác với khoá đã lưu (đã cắt), nên bảng không đóng, màn đọc không dịch lại và hàng "Nghĩa" thiếu nghĩa vừa lưu. Nay cắt hai đầu ngay lúc chọn, ở màn đọc và truyện tranh.
- Suy ra từ video và code, chưa thử trên máy.

## [1.3.1466] - 2026-12-27

### fix: lỗi biên dịch nút Thử lại ở màn Phim, nhạc trên Drive

- `MediaBackupView`: việc của nút "Thử lại" tách thành hàm `retry()`, hết lỗi `ambiguous use of 'init(priority:operation:)'`.

## [1.3.1465] - 2026-12-27

### feat: chọn trình đọc và giọng đọc ở mọi chỗ giống Cài đặt TTS, giọng đã tải lên trên

- **Nhân bản giọng (tab "TTS khác"), Giọng dự phòng, Thuyết minh phim** dùng cùng hai hàng giọng đọc + "Trình đọc" và cùng sheet với Cài đặt TTS: tìm, nghe thử, tải giọng tại chỗ. Giọng dự phòng có thêm "Không dùng", chỉ trình offline; thuyết minh phim không có trình online.
- Giọng chọn làm nguồn mẫu / thuyết minh giữ ở `TTSSourceVoiceSelection`, không đổi giọng của trình đọc. Nguồn mẫu mặc định là vtts, không tự chọn trình online.
- **Sheet chọn giọng** xếp "Giọng của tôi", "Đã tải" (gồm giọng đóng sẵn), "Chưa tải"; tải xong thì giọng lên nhóm Đã tải. Siri, tiện ích, ViPocket, VieNeu Nano không tải riêng từng giọng nên không chia.

## [1.3.1464] - 2026-12-27

### feat: phim, nhạc nhập từ máy lên Drive có mã hoá, thiếu file thì lấy lại được

- **Màn "Phim, nhạc trên Drive"** (Sao lưu & khôi phục): phim, truyện tranh, nhạc nền, giọng NghiTTS nhập từ máy lên thư mục `FreeBookMedia`, mỗi file một lần; tải theo khúc, đứt thì tải tiếp; công tắc tự tải theo lịch Tự động sao lưu và chỉ dùng Wi-Fi (`MediaBackupCoordinator`).
- **Mã hoá trên máy trước khi tải** (`MediaBackupCipher`, AES-256-GCM từng khung 4 MB), cả tên và mô tả file. Khoá gốc ngẫu nhiên bọc bằng mật khẩu người dùng đặt (`MediaBackupEnvelope`); đổi mật khẩu không phải tải lại file.
- **Thiếu file** ở trang phim và màn đọc tranh: "Tải từ Drive" hoặc "Chọn lại file" (`LocalMediaReattacher`), giữ tên, bìa, chỗ đang xem dở.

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

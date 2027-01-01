# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1473] - 2027-01-01

### fix: mất thẻ màn khoá khi nghe truyện, TTS tự giành lại phiên Now Playing

- Anh Bửu 2027-01-01: nghe truyện trên app thật, khoá màn hình không có thẻ điều khiển, tiếng vẫn phát; giọng ext lẫn offline, bản trước và tắt app mở lại đều bị. Code ghi thẻ không đổi từ 1.3.1439 và diff VietTiny không đụng phiên âm thanh/Now Playing.
- `publishNowPlayingInfo` (`TTSManager+NowPlaying`): TTS đang thật sự đọc mà phim/nhạc còn giữ cờ phiên màn khoá thì giành lại (nhường như `setSystemNowPlayingPlaybackState(.playing)`) thay vì bỏ qua ghi thẻ suốt phiên; phiên âm thanh lệch khỏi `.playback/.spokenAudio` không mix thì cấu hình lại; ghi thẻ xong đồng bộ lại lệnh điều khiển.
- Log chẩn đoán mỗi đoạn khi công tắc log bật: tên truyện, rate, category/mode/options của phiên âm thanh, trạng thái app, cờ giữ phiên — phân biệt app không ghi thẻ với iOS không hiện thẻ.
- Chưa thử trên máy.

## [1.3.1472] - 2026-12-31

### feat: trình đọc VietTiny Việt–Anh 24 giọng offline

- Anh Bửu yêu cầu tích hợp đủ 24 giọng VietTiny-TTS v0.6.1 (anhnq1130/quzanh1130, Apache-2.0; lexicon từ sea-g2p Apache-2.0): một bundle zip ~7,0 MB tải một lần từ kho dữ liệu app `tts/viettiny/` (URL/revision/SHA-256/kích thước ở `data-urls.json` nhóm `tts.viettiny`), giải nén ~7,75 MB vào `TTS/VietTiny/`, 24 kHz, song ngữ Việt–Anh một giọng, giọng mặc định Trúc Ly, không nhân bản giọng, không tự đọc nhanh (WAV 1,0×, trình phát kéo tốc độ như DongLao).
- Parity đủ đường như ViPocket: sổ đăng ký offline (sau ViPocket, trước DongLao), trình đọc chính + giọng dự phòng + giọng riêng theo truyện, âm lượng offline riêng, từ điển phiên âm riêng `phien-am-viettiny.plist` (chip gợi ý VTN, bôi đen › Phiên âm, nhập/xuất/chia sẻ, sao lưu), phiên âm tiếng Nhật mặc định bật, nghe thử + nguồn mẫu nhân bản/thuyết minh cả 24 giọng, dung lượng tách dòng VietTiny, khoá tổng hợp tiền tố `viettiny-v0.6.1`.
- Sheet Giọng đọc nhóm 24 giọng theo miền Bắc / Trung / Nam; chưa tải hiện ⬇ mờ + nút tải bundle, đang tải hiện tiến độ/huỷ, đã tải chọn + ▶ thử + xoá bundle (dừng phiên nếu đang đọc/dự phòng, nhả runtime rồi mới xoá, bỏ đệm).
- Chưa thử trên máy.

## [1.3.1471] - 2026-12-30

### fix: mất tên chương sau khi cập nhật mục lục, chữ gốc của hàng bị gạch xuống hàng

- Anh Bửu 2026-12-30: "Thỉnh thoảng a load chương mới thì bị tình trạng mất tên chương, bấm dịch lại thì hết bị". Cập nhật mục lục nạp trang hai lần liền nhau; lượt đầu bị huỷ giữa lúc dịch thì bộ dịch trả tên rỗng mà vẫn được ghi vào `pageCache`. Lượt bị huỷ nay không ghi gì.
- Anh Bửu 2026-12-30: "badge không phải name lớn quá, mà từ gốc bị gạch làm đứng rồi, nhưng đừng tự xuống hàng" (duyệt mockup cùng ngày). Màn duyệt name (lọc local, AI, tiện ích name): chữ gốc luôn một hàng, dài quá thì thu nhỏ; nhãn còn "⊘ chung" / "⊘ riêng". Hàng bị loại ở màn đang lọc cũng giữ một hàng.
- Chưa thử trên máy.

## [1.3.1470] - 2026-12-30

### fix: nút nghe của Reader ở đúng góc và tắt khi chương chưa có chữ

- Anh Bửu 2026-12-30: "nó phải ở góc, chưa tải xong chữ thì vô hiệu hoá nút nghe".
- Lúc màn đọc chưa dựng xong nội dung, khung chứa co lại theo nút nên nút tai nghe nhảy vào giữa màn. Khung nay luôn đầy màn.
- Chương chưa có chữ thì nút mờ và không bấm được. Trước đó bấm lúc này là trình đọc nhận nội dung rỗng.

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

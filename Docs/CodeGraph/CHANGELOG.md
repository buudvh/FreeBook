# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1412] - 2026-12-23

### feat: màn Thông báo còn nguyên sau khi tắt app mở lại

- Anh Bửu: "giờ ko lưu ram nữa, anh muốn xem được mọi thứ kể cả khi tắt app mở lại". Dòng sao lưu / khôi phục, tải model, Gộp VietPhrase và Phiên âm lại ghi trạng thái vào thư mục mới `notification_inbox/` (không dùng cài đặt của app vì phần đó bị gói vào bản sao lưu): dòng xong / lỗi ở lại tới khi bấm "Bỏ qua"; lượt đang chạy mà app tắt hiện lại thành lỗi "Bị dừng giữa chừng vì app đã tắt".
- Tải / xuất / nhập truyện bị cắt vì app tắt: lần mở sau có dòng trong nhật ký Thông báo (`InterruptedWorkInboxRecorder`, không hiện toast). Tác vụ đang chạy mỗi cái một dòng, nhiều tác vụ đang chờ gộp một dòng.
- Sửa mất dòng cũ của nhật ký toast: toast hiện sớm lúc mở app làm app bỏ qua bước đọc danh sách cũ, rồi bấm đọc / vuốt xoá ghi đè cả file. Nay đọc đủ ngay từ đầu, bản ghi cũ hơn không đè bản mới hơn.
- Chương mới: kiểm xong truyện nào lưu truyện đó, tắt app giữa lượt không còn mất các dòng "N chương mới" đã hiện.
- Toast kết quả Gộp VietPhrase chuyển từ màn Từ điển lên màn gốc: gộp xong lúc đứng ở màn khác vẫn có toast và có dòng trong nhật ký. Mở màn Từ điển sau khi nhập lỗi không còn đổi lời lỗi thành "Xong".
- Sửa nhãn: lượt khôi phục xong / lỗi từng hiện nhầm "Sao lưu dữ liệu". Màn Dung lượng có thêm loại "Thông báo".
- Kiểm kiến trúc 0 vi phạm. Chưa build trên macOS — chờ CI; chưa thử trên máy.

## [1.3.1411] - 2026-12-23

### fix: nút Chuyển ở sheet hub bỏ qua truyện đang mở Chi tiết hoặc màn đọc

- Nút "Chuyển" của ô truyện mất nguồn (1.3.1410) bấm được ở mọi màn, nên có thể ghi nguồn mới cho truyện mà màn Chi tiết của nó đang mở bên dưới: Chi tiết giữ tiện ích cũ và tìm truyện theo cặp (link, tiện ích cũ). Nay lượt chuyển hỏi `OpenBookScreenRegistry` (mới, `Views/ContentRouting/`): Chi tiết đếm theo cặp (link chi tiết, tiện ích), màn đọc / xem / nghe của router theo `bookId`, cộng Reader đang mở / lượt khôi phục như trước. Đăng ký bằng token trong `@State` nên sống đúng bằng màn — không dùng `onDisappear` (chạy cả khi Chi tiết bị Reader đẩy lên che).
- Truyện đang mở bị **bỏ qua từng truyện**, lượt chạy tiếp truyện sau (trước dừng cả lượt). Chạy tay (hub, sheet nhấn giữ) ⇒ truyện đó quay lại ô "Cần xem" + toast "N truyện đang mở nên chưa chuyển, đóng màn của truyện rồi bấm Chuyển lại"; tự chuyển ở Kệ thì lần hiện Kệ sau thử lại.
- Danh sách chờ hỏi do coordinator rút đúng lúc lượt bắt đầu (cùng nhịp `isRunning`): đang có lượt Đổi nguồn khác thì bấm "Chuyển" không còn làm mất ô, ô cũng không chớp mất rồi hiện lại. Tới lượt mỗi truyện thì đọc lại `Book`: đã xoá, đã đổi nguồn ở chỗ khác hoặc tiện ích cũ đã cài lại ⇒ bỏ qua (ô ở hub có thể cũ — tránh làm sống lại truyện đã xoá qua luồng Đổi nguồn).
- Chưa build trên macOS — chờ CI; chưa thử trên máy.

## [1.3.1410] - 2026-12-23

### feat: đưa báo bản app mới và truyện mất nguồn vào sheet hub

- Bỏ hai dải báo ở Kệ ("“X” mất nguồn, chuyển sang Y?" và "Có bản mới 1.3.x · xem thay đổi"). Sheet hub có mục mới **"Cần xem"** ngay dưới bốn dòng cố định, trên "Đang chạy", chỉ có mặt khi có tin (anh Bửu duyệt mockup https://claude.ai/artifact/VobhsRhkbeNPob2RY9CNDo).
- Ô "Có bản mới 1.3.x · Xem thay đổi": chạm ⇒ trang con "Bản cập nhật mới" ngay trong sheet (nút ‹, Mở LiveContainer, Bỏ qua bản này — thân trang `AppUpdateDetailContent` dùng chung với sheet ở Cài đặt); × ẩn tới khi có bản mới hơn. Hàng "Phiên bản ứng dụng" ở Cài đặt và chấm đỏ tab Cài Đặt giữ nguyên.
- Ô truyện mất nguồn: "“Tên” mất nguồn · Chuyển sang X?" hoặc "N truyện mất nguồn", nút "Chuyển" bấm được ở mọi màn (như sheet nhấn giữ — truyện đang mở ở Reader thì bỏ qua), × ẩn trong phiên; đang chuyển thì hiện chữ tiến độ + vòng xoay. Việc dò vẫn chạy ngầm mỗi lần trang gốc Kệ hiện (`MissingSourceRebindProbe`, thay `MissingSourceRebindBanner`), chế độ Tự chuyển vẫn tự chạy và báo toast như cũ.
- Còn tin chưa xử lý (bản mới chưa xem thay đổi, truyện mất nguồn chờ hỏi / đang chuyển) ⇒ **nút hub nháy** như khi có việc đang chạy (anh Bửu chọn); chạm hub ở chế độ "Mở thẳng" thì mở trang chính; VoiceOver đọc thêm "có tin cần xem".
- Toast "tiện ích có bản mới" lúc mở app không đổi. Chưa build trên macOS — chờ CI; chưa thử trên máy.

## [1.3.1409] - 2026-12-22

### feat: DongLao all-q8 42,4 MiB thay bản q8_0 một phần 60,4 MiB

- Lượng tử hoá cả backbone, flow head và decoder xuống q8 (`student-allq8.gguf`, 44.488.384 byte) thay file cũ chỉ backbone q8 còn flow/decoder f16 (63.340.864 byte). Kiểm 96 cặp cùng câu/giọng/seed ngày 22/12: WER 0,180 → 0,174, similarity clone trung vị giảm 0,005, ngắt nghỉ/EOS giữ nguyên; anh Bửu nghe A/B mù tốc độ thường, 1,25×, 1,5× và clone Tuấn Anh chấm không khác nhau.
- Model ở `tts/donglao/student-allq8.gguf` của kho dữ liệu app, revision riêng + SHA-256 + kích thước trong `data-urls.json` nhóm `tts.donglao` đọc qua `AppDataManifest.file*`; revision nhóm vẫn ghim giọng preset/encoder/decoder Core ML cũ nên không bắt tải hay biên dịch lại, preset/clone giữ nguyên không clone lại.
- Máy đã tải bản cũ: `isInstalled` chỉ nhận file all-q8 đúng kích thước, tải + kiểm SHA-256 xong `removeLegacyModel()` xoá `student-q8_0.gguf`/`student-f16.gguf`; khoá tổng hợp đổi tiền tố `donglao-allq8` để không phát đệm bản cũ; nhãn dung lượng 60,4 → 42,4 MB.
- Chưa chứng minh trên iPhone thật: tải all-q8/dọn bản cũ, nhiệt đọc dài, đường lui ggml decoder q8 (iPhone thường dùng decoder Core ML riêng nên tổng tải khoảng 86 MiB).

## [1.3.1408] - 2026-12-22

### feat: nâng cấp ViPocket v2 hai giọng Ngọc Huyền / Thiền Tâm Đức

- Model Matcha-TTS + Vocos fp16 44,7 MB thay v1 fp32, hai giọng trong một model song ngữ Việt-Anh: Ngọc Huyền (sid 0, length mặc định 1,00) và Thiền Tâm Đức (sid 1, length 0,85); sheet giọng ViPocket thành hai giọng, nghe thử/tạo mẫu clone/giọng dự phòng/giọng riêng theo truyện theo từng giọng, id giọng v1 cũ hợp lệ hoá về Ngọc Huyền.
- Model ở `tts/vipocket/vipocket_tts_v2_fp16.onnx` của kho dữ liệu app, revision ghim + SHA-256 + kích thước trong `data-urls.json` nhóm `tts.vipocket`; máy đã tải v1 tải v2, kiểm SHA xong tự xoá file v1 fp32/fp16/int8 cũ, từ điển/cài đặt giữ nguyên.
- Phonemizer cập nhật frontend v2.1.3 (`vipocket-phonemizer v0.4.0`), golden khớp; khoá tổng hợp tiền tố `vipocket-v2-fp16` kèm id giọng để không dùng lại tiếng đệm v1; mức gốc RMS ~−18,3 dBFS nên bỏ gain cố định của v1, chỉ ghìm đỉnh, bước phát chung chuẩn hoá −17,8 dBFS.
- Đo trên máy phát triển 2026-12-22: RTF ~0,10 ở 1 luồng (nặng CPU hơn v1 fp32 ~1,6 lần, đa luồng không đáng), Whisper nghe lại đủ nội dung 1,0×/1,25×/1,5× cả hai giọng. Chưa đo nhiệt/chất giọng trên iPhone thật — chờ anh Bửu test.

## [1.3.1407] - 2026-12-22

### feat: Lọc name local thêm địa danh / tổ chức bằng model nhận tên (Core ML, tắt mặc định)

- Model NER tự train (BERT 4 tầng, cắt từ vựng, bảng màu 8 bit, ~33 MB) đăng ở `name-filter/ner/` của kho dữ liệu app, ghim commit trong `data-urls.json` (`nameFilterNer`) + sha256 / kích thước trong `LocalNameFilterNERStore`. Tải lần đầu → biên dịch một lần (`.mlmodelc` cất ở `translate/LAC/`) → tự kiểm với 47 câu golden (id tokenizer phải khớp từng số, nhãn ≥ 97 %); lệch thì bỏ NER và log ❌.
- Công tắc chung mọi truyện "Thêm địa danh / tổ chức bằng model nhận tên" ở Tuỳ chọn của màn Lọc name local, mặc định **tắt** (chưa đo tốc độ / nhiệt trên máy). Bật: mỗi chương chạy model theo khúc ≤ 308 chữ, lấy ORG / LOC (không lấy tên người), làm sạch như `clean_nertok.py`, rồi **hợp** vào đếm của LAC: chỉ thêm từ LAC chưa từng gắn thực thể nào (không bỏ name nào). Đo Python 11 truyện: 3104 → 3314 name, ~124 địa danh / tổ chức mới gần như đều thật.
- `LACPinnedFile` ghi được file trong thư mục con. Log thêm `🧠 [NER]` (ms / chương) vào dòng tổng kết lượt lọc. Chưa build trên macOS — chờ CI.

## [1.3.1406] - 2026-12-22

### chore: workflow CI đổi model NER sang Core ML và tự kiểm

- Thêm `Scripts/ner_coreml_export.py` + `.github/workflows/ner-coreml.yml` (chỉ chạy tay, runner macOS): đổi model NER tự train (rbt4 cắt từ vựng) sang Core ML fp16 / int8 / palettize 4-bit, so logit và nhãn với PyTorch trên 47 câu tự viết, xuất `ner_golden.json` + `report.json` thành artifact. Chưa đăng lên Hugging Face, chưa có code Swift dùng model.

## [1.3.1405] - 2026-12-21

### fix: mọi segment Trình đọc đưa TTS yêu thích lên đầu

- Sheet chọn trình đọc: segment Tất cả/Yêu thích/Hệ thống/Offline/Online đều sắp trình đã ghim yêu thích lên đầu danh sách của segment đó, giữ thứ tự gốc trong từng phần.

## [1.3.1404] - 2026-12-21

### feat: URL dữ liệu quản lý bằng một file data-urls.json chính

- Đưa `Sources/Resources/data-urls.json` vào bundle làm nguồn duy nhất URL/revision/SHA/dung lượng dữ liệu trong app (TTS offline Nghi/VieNeu/vtts/ViPocket/DongLao, dịch, lọc tên, cập nhật app; không ext cài ngoài), code đọc qua `AppDataManifest`.
- Revision ghim của DongLao/ViPocket/VieNeu/CoreML/vtts/LAC và URL cập nhật app chuyển từ hằng số trong code sang đọc json; hành vi tải/kiểm SHA/cache giữ nguyên, dữ liệu đã tải không tải lại.
- Ghi rule vào `AGENTS.md`: thêm dữ liệu data sau này thì thêm vào file json chính, không thêm URL trực tiếp trong code.

## [1.3.1403] - 2026-12-21

### fix: sheet Trình đọc dùng SwiftUI.Group, enum Group lồng che mất Group của SwiftUI

- CI #1528/#1529 đỏ ở bước Build and Archive: `TTSReaderEnginePickerSheet.swift:113` — enum `Group` lồng trong struct che `SwiftUI.Group`, khối `Group { … }` của danh sách bị hiểu thành enum. Sửa ghi rõ `SwiftUI.Group`. Lỗi có từ lượt vuốt chuyển segment (1.3.1400).
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py` PASS, chờ CI; chưa thử trên iPhone thật.

## [1.3.1402] - 2026-12-21

### fix: xoá giọng DongLao xong danh sách cập nhật ngay

- Anh Bửu báo 09:30 21/12/2026: "anh xóa giọng đọc dù đã báo xóa thành công nhưng giọng vẫn hiển thị như chưa xóa, bấm xóa chỗ khác nó mới mất". Nguyên nhân: hàng giọng preset DongLao tính trạng thái từ file trên đĩa (`DongLaoModelStore.isVoiceInstalled`) chứ không từ state quan sát được; xoá giọng preset không đang chọn thì không state nào đổi, danh sách không vẽ lại, hàng vẫn hiện đã tải cho tới lần tương tác kế. Sửa: bộ đếm `voiceListRevision` đọc trong `body`, tăng sau mỗi lần xoá giọng thành công (`DongLaoVoicePickerList+Delete`) ⇒ hàng chuyển ngay sang "chưa tải giọng" kèm nút ⬇.
- Rà các trình còn lại: NghiTTS / VieNeu / vtts xoá xong đều `reload()` bản chụp `@Observable`, ViPocket / xoá model DongLao / clone DongLao đều gán lại `@State` — không dính lỗi này. Toast/xác nhận chuẩn 1.3.1395 giữ nguyên.
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py` PASS, chờ CI; chưa thử trên iPhone thật.

## [1.3.1401] - 2026-12-21

### feat: sheet Trình đọc nhớ segment đã chọn lần trước

- Anh Bửu bổ sung 09:25 21/12/2026: "nhớ segment đã chọn lần trước nữa" — segment Tất cả / Yêu thích / Hệ thống / Offline / Online của sheet chọn trình đọc lưu bền (`ttsReaderPickerSegment`, `@AppStorage`), mở lại sheet vào đúng segment lần trước, qua cả tắt mở app. Chạm ô segment hay vuốt trái / phải đều ghi lại lựa chọn.
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py` PASS, chờ CI; chưa thử trên iPhone thật.

## [1.3.1400] - 2026-12-21

### feat: mục lục sheet nghe viên góc trái + nút top/bottom như Reader; sheet Trình đọc một nấc cố định, vuốt chuyển segment

- Anh Bửu duyệt mockup 09:24 21/12/2026: mục lục sheet nghe (`TTSQuickChapterList`) viên "về chương đang nghe" chuyển góc dưới **trái** (`edge: .leading`), thêm cột ⤒ lên đầu / ⤓ xuống cuối góc dưới phải dùng chung `ChapterTOCJumpButtons` của mục lục Reader; cuộn đầu / cuối theo thứ tự đang hiện (đang tìm ⇒ đầu / cuối kết quả, đảo thứ tự ⇒ đầu / cuối của thứ tự đó), viên xoá chữ tìm rồi cuộn chương đang nghe vào giữa, chương đang nghe giữ tô nổi bật, lề dưới danh sách chừa cột (`ChapterTOCJumpButtons.bottomContentInset`).
- Sheet chọn trình đọc trong Cài đặt TTS cố định **một nấc** `.fraction(0.72)`, bỏ `.large` — không kéo lên large được, danh sách trình cuộn trong nấc cố định (anh Bửu: "cố định 1 nấc cho sheet chọn trình đọc trong cài đặt tts, đừng có nó kéo đc lên large").
- Sheet trình đọc vuốt trái / phải chuyển segment Tất cả / Yêu thích / Hệ thống / Offline / Online (anh Bửu: "cho vuốt trái phải để chuyển segment nữa"): vuốt trái sang segment kế, vuốt phải về segment trước, hai đầu đứng yên; danh sách trượt theo hướng vuốt, chỉ báo segment đang chọn chuyển động theo; cử chỉ chỉ nhận vuốt ngang trội dọc (`simultaneousGesture`) nên không xung đột cuộn dọc danh sách, chạm chọn trình và bấm sao ghim.
- Chỉ thay UI: chọn chương / trình, ghim, dự phòng, tốc độ, từ điển, chuẩn hoá âm lượng giữ nguyên.
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py` PASS, chờ CI; chưa thử trên iPhone thật (viên/cột mục lục sheet nghe, sheet một nấc không kéo large, vuốt segment không xung đột cuộn dọc).

## [1.3.1399] - 2026-12-20

### feat: menu Trình đọc F + ghim — segmented Tất cả/Yêu thích/Hệ thống/Offline/Online

- Anh Bửu duyệt mockup F+ghim 09:17 20/12/2026: hàng "Trình đọc" trong Cài đặt TTS không còn xổ menu dài 11 mục, bấm mở sheet gọn `TTSReaderEnginePickerSheet` có segmented **một hàng** Tất cả / Yêu thích / Hệ thống / Offline / Online (không số trên Yêu thích, mỗi ô chia đều bề ngang, chữ 12,5 pt không xuống dòng). Đủ trình thật: Siri (Hệ thống); NghiTTS, VieNeu, vtts, ViPocket, DongLao (Offline, theo `OfflineTTSRegistry` — trình offline mới tự xuất hiện đúng segment); tiện ích TTS đã cài Google/STV/Bing/Tiktok/ChillAudio… (Online — ext mới tự xuất hiện).
- Mỗi hàng trình gọn: dấu ✓ trình đang dùng, tên ngắn (bỏ hậu tố "(Offline)"), badge nhóm nhỏ, sao ghim ★ ghim/bỏ ghim lưu bền (`ttsReaderPinnedTools`); trình ghim ưu tiên đầu danh sách Tất cả và hiện riêng ở Yêu thích, Yêu thích rỗng hiện hướng dẫn ghim. Chọn trình gán `TTSManager.tool` đúng đường cũ rồi đóng sheet.
- Chỉ thay UI chọn trình: tổng hợp, giọng, dự phòng/tốc độ, từ điển, chuẩn hoá âm lượng giữ nguyên; sheet chọn giọng từng trình như 1.3.1398.
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py` PASS, chờ CI; chưa thử trên iPhone thật (segment đủ một hàng, ghim lưu qua lần mở app, đổi trình mọi nhóm).

## [1.3.1398] - 2026-12-20

### revert: bỏ sheet Giọng đọc offline gom mọi trình (phương án C), về sheet chọn giọng từng trình như 1.3.1396

- Anh Bửu chốt 01:25 20/12 "Thôi revert lại đi": revert toàn bộ commit picker gom 1.3.1397 (`6db2f82`) bằng commit revert mới, không force-push. Bỏ `OfflineVoicePickerSheet`, lọc Loại/Cỡ, hàng "Thêm giọng" xổ, metadata picker trong `OfflineTTSRegistry` và `TTSManager+OfflineVoicePicker`; sheet chọn giọng từng trình (NghiTTS, VieNeu Nano/Turbo, vtts, ViPocket, DongLao, Siri, ext) trở lại đúng như 1.3.1396.
- Giữ nguyên mọi thứ khác của 1.3.1396: khử nhiễu mẫu clone chia khối 8 giây, chuẩn hoá âm lượng offline, tạo mẫu clone từ TTS khác, tự điền tên clone, nút xoá giọng đồng bộ.
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py` PASS, chờ CI; chưa thử trên iPhone thật.

## [1.3.1396] - 2026-12-19

### fix: crash clone Cả hai Nano/Turbo mẫu dài — khử nhiễu chia khối 8 giây

- Anh Bửu báo crash khi clone Cả hai Nano + Turbo với file mẫu 51,7 s (44,1 kHz mono) trên iPhone 11, bản 1.3.1395; log xuất kèm trống dòng, phiên trước kết thúc ở nền — dấu hiệu app bị hệ thống giết vì bộ nhớ, không phải lỗi Swift ném ra. App không có cơ chế xuất file `.ips` của iOS (chỉ xuất log `.txt` của app); `.ips` nằm trong Cài đặt iPhone → Quyền riêng tư & Bảo mật → Phân tích & Cải tiến → Dữ liệu phân tích.
- Nguyên nhân: mẫu dài được cắt còn ~29,5 s cho Nano, nhưng khử nhiễu mới thêm ở 1.3.1392 chạy **một khối** trên toàn đoạn đó. Activation graph `denoiser.onnx` phình theo số khung STFT: đo tái hiện trên máy dev với chính file mẫu của anh, khử nhiễu một khối 29,5 s đỉnh RSS ~1,9 GB, chia khối 8 s đỉnh ~0,85 GB. Turbo không dính vì mẫu cắt 7,9 s trước khử nhiễu và mẫu Nano đã tiền xử lý không khử nhiễu lần hai.
- Sửa `VieNeuReferenceDenoiser`: mẫu dài hơn 8 s chia khối ≤ 8 s chồng lấn 1 s, khử nhiễu từng khối, cộng chồng mờ dần tuyến tính ở vùng chồng; chuẩn hoá đỉnh tính trên toàn mẫu để các khối không lệch mức âm; log số khối. Mẫu ≤ 8 s đi đúng đường một khối như cũ, kết quả không đổi. Áp cho mọi đường dùng denoiser (Nano, Turbo, tạo bản chéo, mẫu từ TTS khác).
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py` PASS; chưa thử lại trên iPhone thật với file mẫu 51,7 s clone Cả hai.

## [1.3.1395] - 2026-12-19

### feat: tự điền tên clone từ giọng nguồn + đồng bộ nút xoá giọng mọi trình

- **Tự điền tên clone khi lấy mẫu từ giọng TTS khác** (anh Bửu báo): tab "TTS khác" của sheet nhân bản VieNeu + DongLao chọn giọng nguồn là ô "Tên giọng" tự điền tên giọng đó (`CloneVoiceNameSuggester` + trạng thái `AutoName` dùng chung hai sheet); trùng tên giọng đã có của trình đích (clone + preset; VieNeu theo đích Nano/Turbo/Cả hai, đổi đích tính lại hậu tố; DongLao clone + 40 preset) thì thêm ` (2)`, ` (3)`… so không phân biệt hoa thường, tên gốc đã có ` (n)` thì tăng `n`. Anh tự sửa tên thì khoá tự điền (đổi giọng nguồn không ghi đè), xoá trắng thì mở lại; rời tab sang Thu âm/Chọn file mà tên vẫn là tên tự điền thì xoá tên. Ext chưa nạp danh sách giọng (`Option.isNameResolved = false`, tên giả "Giọng mặc định/đã chọn") không tự điền lúc chọn; lúc bấm tạo mẫu mới resolve giọng ext một lần trước vòng chunk, lấy tên thật (`name ?? id`) vào `Result.sourceVoiceName` + nhãn nguồn, tạo xong sheet mới tự điền tên thật.
- **Đồng bộ nút xoá giọng mọi trình** (anh Bửu chỉ rõ nút xoá đang khác nhau): chuẩn chung `TTSVoiceDeleteButton.State` — giọng xoá được có **cả** 🗑 cuối hàng **lẫn** nhấn giữ "Xoá giọng" (thêm 🗑 cho clone VieNeu, nhấn giữ cho Turbo preset + clone DongLao); giọng không xoá được (Nano preset chung gói, vtts đóng sẵn, Siri, tiện ích online) nhấn giữ hiện mục xoá khoá kèm lý do ngắn, chưa tải/đang tải cũng khoá cả 🗑 lẫn nhấn giữ kèm lý do (sửa NghiTTS nhấn giữ vẫn xoá được lúc đang tải). Một khuôn xác nhận `ttsVoiceDeleteConfirmation` (tiêu đề Xoá giọng "X"?, nút Xoá giọng/Huỷ, câu phụ nói xoá gì/giữ gì/lấy lại thế nào), dấu nháy “ ” và toast `Đã xoá giọng "X".` / `Lỗi xoá giọng "X": …` thống nhất mọi trình.
- **Xoá từng giọng preset DongLao đã tải** (`DongLaoModelStore.deleteVoice` xoá `Voices/<id>.npy`, giữ model/clone/encoder): đang chọn/dự phòng thì trỏ lựa chọn về preset đã tải (ưu tiên mặc định), đang đọc bằng giọng đó thì dừng phiên + nhả runtime + bỏ đệm như xoá model; clone DongLao xoá lúc đang đọc bằng giọng đó cũng dừng phiên + bỏ đệm như vậy, và nhấn giữ clone có thêm Đổi tên như VieNeu (`DongLaoClonedVoiceStore.rename`, trùng tên clone/preset thì báo lỗi). Xoá gói encoder DongLao (~312 MB) nay hỏi lại; hàng "Xoá model DongLao" hiện cả khi đang tìm kiếm, câu xác nhận nhắc giọng clone/gói encoder được giữ. NghiTTS xoá giọng đang lưu cho dự phòng thì khoá `nghittsVoice` trỏ về giọng mặc định (cả "Xoá tất cả giọng NghiTTS"), đang đọc bằng giọng đó (chính/dự phòng) thì dừng phiên + bỏ đệm.
- Chưa làm (rà nút khác trên hàng, ghi nhận): tạo bản chéo trên hàng chỉ VieNeu Nano↔Turbo có (trình khác lấy mẫu qua tab "TTS khác" của sheet clone), đổi tên chỉ giọng clone VieNeu/DongLao (giọng tự nhập NghiTTS/vtts tên gắn với file), từ điển phiên âm Siri/tiện ích không có. Nghe thử/chọn/badge các hàng đã chung khuôn sẵn.
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py` PASS; CI #1520 đỏ một lỗi biên dịch (gán trạng thái xoá trong if/else ở hàng `@ViewBuilder` VieNeu) đã sửa bằng biểu thức một dòng; chưa thử trên iPhone thật (tự điền tên ext chưa nạp danh sách, xoá preset DongLao đang chọn/đang đọc, mục xoá khoá nhấn giữ).

## [1.3.1394] - 2026-12-19

### feat: tạo mẫu clone giọng từ giọng TTS khác (ext online, Siri, offline)

- Anh Bửu yêu cầu: sheet nhân bản giọng VieNeu Nano/Turbo và DongLao (hai trình có clone) thêm nguồn mẫu "TTS khác" bên cạnh Thu âm/Chọn file. Khối dùng chung `CloneSampleSourceSection`: chọn trình + giọng nguồn, sửa đoạn văn mẫu, bấm tạo ⇒ tổng hợp thành file WAV mẫu (`CloneSampleSynthesizer`), hiện giọng nguồn + độ dài, nghe lại và lưu clone như file chọn tay, đi qua đúng tiền xử lý đích (DongLao chọn đoạn 5 s nhiều tiếng nhất + chuẩn hoá −23 dBFS; Nano cắt lặng + khử nhiễu, style 5 s đầu + x-vector tới 30 s; Turbo cắt lặng + khử nhiễu cắt 7,9 s). Giọng clone cũ, giọng dự phòng và từ điển không đổi.
- Nguồn giọng (`CloneSampleSourceCatalog`): ext TTS đã cài (online, vd g.tts — danh sách giọng đã nạp thì liệt kê từng giọng, chưa nạp thì một mục giọng mặc định/đã chọn và chỉ nạp khi bấm tạo), Siri/giọng hệ thống ghi thành file bằng `AVSpeechSynthesizer.write` (`SiriSampleWriter`, hạn 60 s, huỷ được), và mọi trình offline theo `OfflineTTSRegistry` (NghiTTS, VieNeu Nano/Turbo, vtts, ViPocket, DongLao; preset + clone + tự nhập) nên trình/giọng mới tự xuất hiện. Giọng chưa tải model/giọng vẫn liệt kê kèm lý do, không tự tải — tải ở sheet Giọng đọc. Online chỉ gọi mạng khi bấm tạo; lỗi mạng/model/giọng báo trong sheet, huỷ được giữa các câu; tạo xong trả engine nguồn về trạng thái trình đọc như đường thử giọng.
- Đoạn văn mẫu mặc định tiếng Việt giàu âm vị, đủ thanh điệu + phụ âm đầu/cuối, câu kể tự nhiên, tránh số/ký tự đặc biệt/tên riêng: DongLao/Turbo ~44 từ (8–10 s), Nano/Cả hai ~71 từ (15–20 s, câu đầu liền mạch phủ 5 s đầu). Sửa được trong sheet, hiện số từ + ước lượng thời lượng (~4,3 âm tiết/giây), cảnh báo cam nếu ngắn hơn ngưỡng trình đích (35 từ/8 s; Nano 60 từ/15 s), nút về đoạn mặc định, đoạn sửa lần cuối lưu theo trình đích (`cloneSampleText.<đích>`) dùng lại lần sau.
- Tổng hợp từng câu rồi nối: cắt lặng hai đầu mỗi câu (giữ 0,08 s) + chèn 0,25 s giữa câu; ext online tự chia ≤180 ký tự/request (câu dài chia ở dấu phẩy/khoảng trắng), offline ≤400 ký tự. Truyện đang đọc thì không tạo mẫu.
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py` PASS; chưa thử trên iPhone thật (ghi Siri thành file, ext g.tts tạo mẫu, chất lượng clone từ tiếng máy).

## [1.3.1393] - 2026-12-19

### feat: chuẩn hoá âm lượng TTS offline về mốc ext g.tts −17,8 dBFS

- Anh Bửu duyệt chuẩn hoá sau khi đo lệch giữa các trình so với ext g.tts (RMS tiếng nói −17,6…−17,9 dBFS, −19,3 LUFS): DongLao nhỏ hơn 2,5–3,7 dB, Nano to hơn 0,7–1,0 dB, Turbo nhỏ hơn 0,2–1,8 dB, vtts to hơn ~0,8 dB, ViPocket to hơn ~2,5 LUFS, NghiTTS dao động theo đỉnh. Mốc 100 % nay là RMS tiếng nói **−17,8 dBFS** cho mọi trình offline.
- `TTSPlaybackVolumeStage` (bước phát chung: hàng đợi offline, đoạn giọng dự phòng, ▶ thử giọng NghiTTS/vtts/ViPocket/DongLao/VieNeu) đo RMS từng đoạn sinh ra theo khung 20 ms bỏ khung dưới −45 dBFS (như `VttsLoudness`), kéo về mốc rồi nhân % người dùng chọn (khác 100 % nhân tương đối quanh mốc như trước); gain bù giới hạn ±12 dB, ghìm đỉnh mềm −1 dBFS (`TTSPeakLimiter`) kể cả khi đỉnh gốc đã cao, đoạn dưới 0,4 s tiếng thật không chuẩn hoá (tránh bơm tiếng thở) chỉ nhân %. vtts giữ bước chỉnh tiếng + kéo về −17 dBFS lúc tổng hợp, bước phát hạ nốt về mốc chung.
- Chuẩn hoá lúc phát nên tiếng trong bộ đệm/khoá tổng hợp không đổi: đổi % không tổng hợp lại, đoạn đệm dùng lại vẫn đúng mức, không đổi tốc độ. Log `[TTSVolume]` ghi RMS đo được + gain bù + mức ghìm. Chữ hướng dẫn thẻ Âm lượng đổi theo mốc mới.
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py`; chưa nghe so trên iPhone thật.

## [1.3.1392] - 2026-12-19

### fix: clone giọng VieNeu Nano cắt lặng + khử nhiễu mẫu như upstream

- Anh Bửu báo Nano clone hên xui lúc giống lúc không, duyệt sửa theo upstream sau khi nghe A/B trên hai mẫu thật (Tuấn Anh gốc 117,5 Hz: app cũ 130,0 Hz, upstream 120,2 Hz; Google gốc 208,3 Hz: app 207,4 Hz, upstream 207,6 Hz). Nguyên nhân: Nano lấy style từ 5 giây đầu nguyên thô, không cắt lặng, không khử nhiễu, trong khi `prepare_reference` upstream mặc định cắt lặng hai đầu + khử nhiễu; Turbo trong app đã có hai bước này, Nano bị bỏ sót. Chuẩn hoá âm lượng không áp cho VieNeu (encoder tự triệt tiêu gain, đo cosine 0,985–0,998 khi lệch ±12 dB); không chọn cửa sổ 5 giây nhiều tiếng nhất (kết quả trái chiều), không cố định seed — độ trôi cao độ theo đoạn do seed ngẫu nhiên là trần model.
- `VieNeuVoiceCloner.enroll` tiền xử lý mẫu: cắt lặng hai đầu (`VieNeuSilenceTrimmer`, tương đương librosa trim top_db=30 như Turbo) → khử nhiễu `denoiser.onnx` (ngữ cảnh ORT riêng nhả trước ngữ cảnh clone 3 graph, hai đỉnh bộ nhớ không chồng) → style 5 giây đầu của đoạn đã tiền xử lý, x-vector trên đoạn đó tối đa 30 giây. Công tắc "Khử nhiễu mẫu" trên sheet dùng chung Nano/Turbo, mặc định bật, tắt được; "Tạo bản Nano" từ mẫu gốc khử nhiễu, từ tiếng máy đọc thì không (như đường Turbo).
- Mẫu giữ lại trong kho Nano là đoạn đã tiền xử lý (WAV), cờ `samplePreprocessed` trên bản ghi để "Tạo bản Turbo" / lượt "Cả hai" không khử nhiễu lần hai; giọng clone cũ và mẫu cũ giữ nguyên. Gói graph clone Nano thêm `denoiser.onnx` dùng chung gói Turbo (luôn tải cùng gói như Turbo); xoá gói clone Nano/Turbo giữ `speaker_encoder` + `denoiser` khi gói còn lại đang dùng. Log lượt clone Nano ghi giây mẫu gốc/cắt lặng đầu/đuôi/khử nhiễu/giây còn lại.
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py` PASS; chưa thử clone lại trên iPhone thật.

## [1.3.1391] - 2026-12-19

### fix: clone giọng DongLao chọn đoạn 5 giây nhiều tiếng nhất + chuẩn hoá âm lượng mẫu

- Anh Bửu báo giọng clone DongLao không giống dù cắt mẫu tối đa, gửi hai mẫu thật (Tuấn Anh 15 s, Google Cloud TTS 57 s bản 1,25×) để kiểm. Đo được: không lỗi transpose/lưu nạp embedding; nguyên nhân chính là app không chuẩn hoá âm lượng mẫu (encoder nhạy mức âm, giọng preset quanh RMS tiếng nói −23 dBFS, hai mẫu của anh to hơn dải đó 5–7 dB — Tuấn Anh −15,6 dBFS, Google −18,4 dBFS) và chỉ lấy đoạn đầu cắt ở chỗ ngắt nên phần giữ chỉ còn ~3,2–3,4 s tiếng thật vì khoảng lặng giữa câu. Clone thử cách mới (chọn đoạn nhiều tiếng nhất + chuẩn hoá −23 dBFS) cho đoạn đọc dài, anh nghe chấm ~70% giống giọng gốc và duyệt sửa theo cách này; cách gộp embedding 15 giây không áp.
- `DongLaoPromptTrim` viết lại: VAD mức âm khung 25 ms/hop 10 ms (ngưỡng theo percentile 10/90 của chính mẫu), quét toàn mẫu bước 0,25 s chọn cửa sổ 5 s nhiều khung tiếng nhất (kiểm chứng thuật toán trên hai mẫu của anh chọn đúng 9,25 s / 6,25 s như bản thử), cắt lặng đầu giữ 0,1 s / lặng đuôi giữ 0,12 s, căn lưới frame 1920, fade-out 30 ms, chuẩn hoá RMS phần tiếng nói về −23 dBFS với gain giới hạn ±12 dB và đỉnh ghìm ≤ 0,95. Mẫu dài bao nhiêu cũng nhận, tự chọn đoạn tốt nhất; giọng clone đã tạo trước đó không bị đụng.
- Cảnh báo mẫu kém: tiếng thật dưới 1 s hoặc RMS dưới −40 dBFS thì toast kèm cảnh báo giọng có thể kém giống; gần như không có tiếng (tiếng thật dưới 0,5 s) thì báo mẫu quá ngắn như cũ. Log encode thêm giây tiếng thật/RMS/đỉnh/gain/frames. Chữ hướng dẫn sheet clone đổi sang thu nói liền mạch 8–10 giây, ít ngắt câu dài, app tự chọn đoạn tốt nhất.
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py` PASS; chưa thử clone lại trên iPhone thật.

## [1.3.1390] - 2026-12-19

### feat: sổ đăng ký TTS offline + chia sẻ/nhập từ điển phiên âm giữa các TTS

- Anh Bửu: "ext tts thêm ext nó tự thêm option thêm giọng, em nên sửa offline lại như vậy đi" + "thêm option chia sẻ/nhập vào từ điển phiên âm giữa các tts với nhau, có 3 option như nhập". `OfflineTTSRegistry` là một nguồn sự thật cho trình offline (tool, nhãn menu/hàng/tên ngắn, có tuỳ chọn thêm giọng clone/nhập hay không): menu Trình đọc, nhãn giọng dự phòng và danh sách chia sẻ từ điển đều đọc từ sổ này — thêm trình offline mới là tuỳ chọn giọng/dự phòng/từ điển tự xuất hiện theo.
- Màn từ điển phiên âm của cả năm trình offline (NghiTTS, VieNeu, vtts, ViPocket, DongLao) có mục "Nhập từ TTS khác": chọn trình nguồn ⇒ popup 3 cách như nhập file (Thay thế toàn bộ / Gộp / Chỉ thêm key mới, `DataImportMode`) ⇒ `PhoneticDictionaryImporter.importFromTTS` đọc bảng nguồn, nhập vào đích với khoá chuẩn hoá theo đích, toast số mục, nạp lại danh sách.

## [1.3.1389] - 2026-12-19

### feat: giọng dự phòng đang phát thì nút/popup Tốc độ chỉnh tốc độ dự phòng

- Anh Bửu: "nói giọng đang phát dự phòng thì hiển thị tốc độ dự phòng bấm vào lúc đó chỉnh được tốc độ dự phòng (trên popup tốc độ có badge dự phòng và badge tên tts dự phòng)". Nút Tốc độ của sheet nghe hiện tốc độ dự phòng khi đoạn đang phát do giọng dự phòng đọc (`TTSWidgetStateReader` theo đoạn hiện tại); popup Tốc độ mở trong lúc đó chỉnh tốc độ dự phòng của engine đó (chung khoá màn Giọng dự phòng), áp ngay cho đoạn đang phát, header có badge "Dự phòng" + badge tên TTS dự phòng. Đoạn online thì như cũ.

## [1.3.1388] - 2026-12-19

### feat: DongLao tải từ kho dữ liệu app, decoder Core ML luôn tự động, badge Core ML ngoài sheet

- Model q8_0 + 40 giọng preset + encoder clone + gói decoder Core ML chuyển nguồn sang kho dữ liệu app `tts/donglao/` ghim một revision `DongLaoModelStore.dataRevision` qua `AppDataRepository`, bỏ nguồn tạm kho gốc. `encoder.weights` trên kho cắt 8 phần: tải từng phần kiểm SHA-256 (phần đúng giữ lại khi tải dở), ghép rồi kiểm SHA toàn file, tiến độ/huỷ/xoá gói giữ nguyên.
- Bỏ công tắc Tự động/Bật/Tắt decoder Core ML (anh Bửu đo iPhone 11: sẵn sàng Core ML, đọc 10 phút nominal/fair, CPU ~22,5%, RTF 0,12 ở 1,5×): luôn tự động tải/biên dịch/tự kiểm, lỗi lui ggml, marker chống crash-loop giữ nguyên, dòng trạng thái giữ trong sheet Giọng đọc.
- Badge sheet nghe theo route từng đoạn: "DongLao · Core ML" khi decoder Core ML chạy, "DongLao · ggml" khi lui, như VieNeu "Turbo · AMX".

## [1.3.1387] - 2026-12-19

### feat: clone giọng DongLao — encoder ONNX tải riêng ~312 MiB, UI đồng bộ khuôn VieNeu, mẫu dài tự cắt 5 giây

- Anh Bửu chốt thêm clone giọng DongLao đầy đủ + "Clone giọng UI đồng bộ theo Vieneu cho anh nhé, nếu âm thanh dài quá thì cắt ngắn về tối đa". Runtime C++ `dtts_*` không có đường encode mẫu → embedding (upstream cũng dùng encoder ONNX riêng cho bản GGUF) nên app chạy encoder bằng ORT sẵn có: `wave [1,1,N]` → `voice_latents [1,frames,64]`, 2 luồng intra-op tắt spinning, session nạp một lượt rồi nhả (312 MiB không giữ RAM). Kiểm chứng trên VM trước khi viết Swift: encoder thật chạy với mẫu 2,72 s → 34 frame × 64, ~3,9 s ở 2 luồng; định dạng `.npy` giọng clone kiểm bằng NumPy (đọc lại khớp embedding).
- Gói encoder 3 file (`config.json` 1.561 byte, `encoder.onnx` 186.412 byte, `encoder.weights` 326.627.328 byte ≈ 311,5 MiB) tải riêng khi clone lần đầu qua `ModelDownloadCenter` đích `donglao-encoder` (tiến độ theo byte, huỷ được, xếp hàng cùng hàng đợi `sea_g2p.bin`), **không** đóng gói IPA, kiểm kích thước + SHA-256 từng file (đối chiếu LFS kho gốc qua HF API 2026-12-19, khớp file local). Nguồn tạm tải thẳng kho gốc `DongLao/DongLao-TTS-v1-onnx` commit ghim `8c6edae3` — lệch tạm khỏi kho dữ liệu app như model DongLao, chờ chép vào `tts/donglao/encoder/` của `TangCongCacData` rồi đổi URL/ghim. Xoá gói encoder ở sheet clone (giọng đã clone vẫn đọc được).
- UI đồng bộ khuôn clone VieNeu (`DongLaoVoiceCloneSheet` theo `VieNeuVoiceCloneSheet`): hàng đầu "Nhân bản giọng đọc" (đũa thần, chevron) ở màn chọn giọng DongLao → sheet đo trước segmented "Thu âm" | "Chọn file" (tái dùng `VieNeuVoiceRecorder` + `DocumentPickerPresenter`), section "Mẫu giọng" (nút mic tròn, đồng hồ, thanh mức âm, "Nghe lại mẫu", hàng "Đã cắt", "Tên giọng"), section "Dùng cho" (DongLao + "Cần tải" khi thiếu encoder), tiến trình tải/encode + huỷ tải, nút chữ "Lưu". Mẫu giải mã mọi định dạng AVFoundation đọc được → mono 24 kHz → `DongLaoPromptTrim` port `trim_prompt` upstream: bỏ lặng đầu, dài hơn tối đa **5 giây** (`max_voice_prompt_sec`) thì cắt ở chỗ ngắt trong [3, 5] giây trên lưới frame thay vì cắt giữa từ, fade-out 30 ms; thu âm tự dừng ở 10 giây rồi cắt như file. Đã cắt thì hiện hàng "Đã cắt X → Y" + toast, không báo lỗi/từ chối; mẫu dưới 1 giây mới báo quá ngắn.
- Giọng clone lưu bền vững `TTS/DongLao/ClonedVoices/<clone-uuid>.npy` + `index.json` (tên, ngày tạo) qua `DongLaoClonedVoiceStore`; `DongLaoVoiceCatalog.voice(id:)` tra cả clone nên giọng clone dùng như giọng thường ở mọi đích: mục "Giọng clone" trong màn chọn giọng (chạm chọn, ▶ thử giọng, 🗑 xoá từng giọng — đang chọn giọng bị xoá thì về mặc định), hàng tóm tắt giọng, giọng dự phòng (tên + fingerprint theo id), tốc độ/âm lượng theo truyện, đích thêm phiên âm/từ điển khi đang nghe giọng clone (tích sẵn DongLao theo trình đọc). Xoá model DongLao không xoá giọng clone/encoder; file clone mất/hỏng thì báo lỗi thật, không tải preset thay.
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py` PASS + encoder/định dạng `.npy` kiểm trên VM; chưa thử trên iPhone thật (thu âm, tải encoder 312 MiB, thời gian/nhiệt encode trên A13, chất lượng giọng clone).

## [1.3.1386] - 2026-12-19

### feat: mặc định bật phiên âm tiếng Nhật + áp dụng từ điển phiên âm cho mọi trình đọc offline

- Anh Bửu chốt 2026-12-19: "mặc định các tts offline để bật phiên âm nhật và từ điển phiên âm nha". Rà cả năm trình offline (NghiTTS, VieNeu Nano/Turbo, vtts, ViPocket, DongLao): cả năm đều đã có xử lý phiên âm tiếng Nhật (NghiTTS kana→romaji→âm Việt, VieNeu tên Nhật theo âm tiết, vtts/ViPocket/DongLao profile `.spelling` qua `TTSJapaneseTextTransliterator`) và công tắc áp dụng từ điển phiên âm riêng — chỉ **mặc định** lệch: phiên âm Nhật vtts/ViPocket/DongLao thiếu khoá = tắt, từ điển VieNeu thiếu khoá = tắt.
- Phiên âm tiếng Nhật: `TTSJapaneseTransliterationSettings.isEnabled` — khoá đã lưu (kể cả `false` tắt thủ công) tôn trọng nguyên; NghiTTS/VieNeu giữ đường chép khoá cũ (thiếu = bật); vtts/ViPocket/DongLao thiếu khoá nay trả **bật** qua `offlineTools` và **không ghi khoá** khi đọc mặc định, nên còn phân biệt được "chưa từng gạt" với "đã tắt thủ công". Siri / TTS tiện ích không phải trình offline, giữ mặc định tắt. Chữ help ba hàng vtts/ViPocket/DongLao đổi "mặc định tắt" → "mặc định bật".
- Áp dụng từ điển phiên âm: NghiTTS/vtts/ViPocket/DongLao/từ điển chung vốn thiếu khoá = bật; VieNeu đổi sang thiếu khoá = **bật** — mọi chỗ đọc gom qua `VieNeuPhoneticLexicon.isEnabled` (`object(forKey:) as? Bool ?? true`): pipeline, fingerprint giọng dự phòng, `VieNeuForeignTextClassifier`, màn từ điển VieNeu, `VieNeuJapaneseFlags` (giá trị đầu + `refresh()`). Máy đã tắt thủ công từ điển VieNeu (khoá `false`) giữ nguyên tắt.
- Hệ quả có chủ ý: máy chưa từng gạt hai công tắc này sẽ đọc khác đi (tên Nhật phiên âm, từ điển VieNeu áp) từ bản này; đệm tiếng cũ không tự xoá nhưng snapshot/fingerprint đã gồm hai công tắc nên đóng Cài đặt là dựng lại đoạn.
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py` PASS; chưa thử trên iPhone thật.

## [1.3.1385] - 2026-12-19

### feat: DongLao đủ đường từ điển phiên âm riêng + vá parity model, dung lượng, xoá model

- Rà parity DongLao với ViPocket (1.3.1381) / NghiTTS / VieNeu / vtts / Siri theo checklist trình đọc offline: điểm thiếu chính là từ điển phiên âm riêng (tts.md ghi "không từ điển phiên âm riêng lượt đầu"). Nay đủ đường như ViPocket/vtts: kho riêng `DongLaoPhoneticDictionary` (`phien-am-donglao.plist`, khoá hạ chữ thường giữ dấu NFC, công tắc `donglaoDictionaryEnabled` thiếu = bật), `DongLaoPhoneticLexicon` thật thay bản rỗng/tắt (profile `.dongLao` `.allWords` đã khai sẵn), màn `DongLaoPhoneticDictionaryView` (tìm, nạp 100/lượt, chạm sửa, xoá/vuốt, "+", Nhập/Xuất .plist/.json/Xoá tất cả, công tắc Áp dụng đầu trang) mở từ hàng "Từ điển phiên âm DongLao · Bật ›" ở Cài đặt TTS + Giọng dự phòng, đích lưu "DongLao" ở popup Lưu của sheet thêm từ (bôi đen › Phiên âm, trình đọc đang là DongLao thì tích sẵn DongLao), chip gợi ý badge DLA (nhấn giữ xoá đúng kho) ở sheet Thêm từ / Sửa từ, nhập file `PhoneticDictionaryImporter.importDongLao`, sao lưu/khôi phục qua `BackupPaths.ttsDictionaryFiles` + nạp lại sau khôi phục, `TTSSettingsSnapshot.dongLaoDictionaryEnabled` + fingerprint giọng dự phòng gồm công tắc từ điển (đổi công tắc là dựng lại đoạn, bỏ đệm cũ).
- Cách đọc từ điển DongLao không chèn nguyên văn: `dongLaoReading` trong `OfflineTTSTextPipeline` chuẩn hoá chữ số trong cách đọc (SeaG2P không đọc chữ số), gạch nối âm tiết giữa hai chữ thành khoảng trắng ("ki-lô-mét" → "ki lô mét", gạch nối nguyên văn thành dấu câu bị `dtts_ids_from_phonemes` bỏ), gấp macron āīūēō; áp cả cách đọc từ điển chung khi đọc DongLao. Từ điển riêng thắng chung, áp trước phiên âm tiếng Nhật như các trình khác.
- Vá parity còn lại: `sea_g2p.bin` sai kích thước thì tải lại (predicate chung `needsModelDownload`/`needsG2PDownload`/`isModelFileValid`/`isG2PFileValid` cho nhãn dung lượng lẫn lượt tải, khuôn ViPocket; trước chỉ kiểm tồn tại); lỗi thiếu bộ phiên âm gọi đúng tên `dictionaryMissing`; xoá VieNeu Nano giữ `sea_g2p.bin` khi còn model DongLao đúng kích thước (trước chỉ giữ cho ViPocket — xoá Nano là DongLao hỏng ngầm); lượt tải DongLao tính vào `isVieNeuBusy` (cùng ghi `sea_g2p.bin`, chặn xoá dữ liệu VieNeu giữa lượt); xoá model DongLao dừng phiên đang đọc (chính/dự phòng), chờ nhả engine ngoài main (`releaseRuntimeAndWait`, `release()` không còn chặn main) rồi mới xoá file, bỏ tiếng đệm, không xoá `sea_g2p.bin`; đoạn rỗng sau pipeline (chỉ sound-tag/URL/ký hiệu) trả im lặng thay vì ném `emptyOutput`; khoá đệm `TTSSynthesisIdentity` gắn `donglao-q8_0-<route>` (đổi model/route không phát lại tiếng cũ); màn Dung lượng có dòng riêng "DongLao · model + N giọng" (`TTS/DongLao`, trước rơi vào "Khác của TTS"), nhãn từ điển thêm DongLao; chữ help âm lượng/tốc độ nêu DongLao.
- Đã có sẵn, kiểm lại đạt: cặp `isLocalEngine`/`isExtensionTool`, `localEngine`, persist/resetPrefetch, buffer settings, phiên âm tiếng Nhật (hàng + khoá riêng), giọng dự phòng + fingerprint, tốc độ/âm lượng theo truyện, thử giọng, trạng thái chưa tải ở hàng tóm tắt giọng, log session, `TTSToolDataCleaner` (DongLao trong danh sách miễn trừ), huỷ tổng hợp giữa chừng (cờ huỷ bắc cầu callback native). Cố ý không làm lượt này: ThermalGovernor (một model, nhiệt đã theo dõi qua log/route Core ML).
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py` PASS; chưa thử trên iPhone thật (bôi đen thêm phiên âm, màn từ điển, xoá model lúc đang đọc).

## [1.3.1384] - 2026-12-19

### feat: DongLao decoder Core ML — latent API, gói f8 tự kiểm golden, công tắc A/B, lui ggml

- Anh Bửu báo DongLao đọc ~55 s nhiệt lên serious (1.3.1383 đã đổi q8_0 + chunk 16) và chốt điều tra Core ML tự làm hết: spike 2026-12-19 kết luận chỉ decoder (~60–68% thời gian khung) qua được ORT Core ML EP, LM ở lại ggml; graph decoder tĩnh f=8 viết lại bỏ `Sin`/`Pad` (ORT 1.24.2 trong app không có builder MLProgram cho hai op này — Snake thành đa thức Chebyshev bậc 7, Pad gộp vào `Conv.pads`, 753 node) cho wave SNR ~119 dB so graph động trên ORT CPU.
- Runtime: patch `Scripts/ci/donglao_patches/dtts-latent-api.patch` áp lên bản clone upstream commit ghim trong `build_donglao_ios.sh` (không áp sạch là dừng build), thêm `dtts_generate_latents`/`dtts_free_latents`/`dtts_latent_dim` — exported symbols 11 → **14**, smoke Swift tham chiếu 3 symbol mới; chạm `build_audiocpp_ios.sh` để khoá cache CI đổi theo (khoá chỉ hash script đó). Patch kiểm trên VM: áp sạch lên `e83aaef`, biên dịch native đủ 14 symbol, smoke q8_0 cùng seed latent 37 khung = stream 37 khung/71.040 mẫu, latent → decoder ONNX f8 + fade khớp wave ggml SNR 72,4 dB (lệch do decoder ggml f16). `dtts_stream` ggml giữ nguyên làm đường lui.
- Swift: `DongLaoCoreMLPackage` tải gói f8 (`decoder_f8.onnx` 198.993 byte + `decoder.weights` 46.061.056 byte + `golden.bin` 126.988 byte, kiểm kích thước + sha256 theo hằng trong code) từ kho dữ liệu app `tts/donglao/coreml/` qua `AppDataRepository`; `DongLaoCoreMLDecoder` session MLProgram/CPUOnly/threads=2 theo mẫu VieNeu, state carry 18 tensor, fade khớp engine.cpp; `DongLaoCoreMLRoute` chuẩn bị ở nền khi tải xong model/engine khởi động — chỉ biên dịch khi app ở tiền cảnh, marker `compiling-<revision>` trước khi biên dịch thật, kiểm đúng 1 partition + golden SNR ≥ 90 dB rồi ghi `verified-<revision>`; mở app thấy marker compiling sót (chết giữa biên dịch, ca A13) hoặc biên dịch/tự kiểm hỏng ⇒ `disabled-<revision>`, tắt route cho revision đó dùng ggml, không tự thử lại. Lỗi decode một chunk ⇒ chạy lại chunk bằng ggml cùng seed; ≥3 lỗi tắt Core ML tới lần mở app sau; thiếu RAM/rời DongLao nhả session giữ cache.
- Công tắc A/B `donglaoCoreMLDecoder` auto (mặc định)/on/off + dòng trạng thái ở màn chọn giọng DongLao: auto tự chuẩn bị khi dùng DongLao, on thử lại cưỡng bức (gỡ dấu tắt), off luôn ggml. **Mặc định an toàn**: gói chưa có trên kho/chưa verified/lỗi bất kỳ thì đọc ggml q8_0 như thường — gói đã tải lên kho, `DongLaoCoreMLPackage.revision` ghim commit kho `f5169ab` chứa `tts/donglao/coreml/`. Khoá tổng hợp thêm thành phần route (`coreml`/`ggml`) để đệm tiếng hai route không dùng lẫn khi đo A/B; log từng chunk `route/generate_ms/decode_ms/RTF/thermal` + dòng đoạn của service thêm route/generate_ms/decode_ms. Xoá model DongLao xoá luôn gói/cache/marker Core ML.
- Chưa build tại chỗ (Linux, không Xcode) — kiểm `check_architecture.py` PASS + CI Build Unsigned IPA; chưa thử trên iPhone thật (partition thật, thời gian/RAM biên dịch A13, tốc độ + nhiệt CPUOnly fp32 so ggml f16 1 luồng — cần đo A/B trên máy).

## [1.3.1383] - 2026-12-19

### perf: DongLao đổi GGUF f16 sang q8_0 60,4 MB, chunk_frames 4 lên 16 giảm nhiệt

- Anh Bửu báo DongLao f16 đọc ~55 s thì nhiệt máy lên serious ⇒ đổi model tải về từ f16 81.035.584 byte sang **q8_0 63.340.864 byte (60,4 MiB)**, kho gốc `DongLao/DongLao-TTS-v1-q8_0-gguf` commit ghim `baa5c655`, SHA-256 `dc22ff33…` (đối chiếu HF API công khai 2026-12-19: LFS sha256/size khớp file local, HEAD resolve đúng size/etag). Backbone q8_0, flow head + decoder vẫn f16 theo model card gốc.
- Máy đã tải f16 (1.3.1382): `isInstalled` chỉ nhận file q8_0 đúng kích thước nên app báo chưa tải và tải bản mới; tải + kiểm SHA-256 xong `removeLegacyModel()` xoá `student-f16.gguf` (xoá hỏng chỉ ghi log, khuôn ViPocket). Nút xoá model xoá cả q8_0 + f16 cũ + giọng, không đụng `sea_g2p.bin`. File q8_0 sai kích thước cũng tải lại thay vì coi như đã có. Khoá tổng hợp đổi tiền tố `donglao-f16` → `donglao-q8_0` để không phát lại tiếng đệm bản cũ; mọi nhãn dung lượng 81,0 → 60,4 MB.
- `chunk_frames` 4 → **16** (`first_chunk=1`, `overlap=0` giữ nguyên): field thường của `dtts_params`, không cần vá upstream/build script. Ramp native 1 → 2 → 16 khung/decoder call nên tiếng đầu vẫn ra sớm; app gom trọn chunk mới phát nên không thêm độ trễ nghe, huỷ kiểm ở mỗi callback. Chọn 16 theo đo trước trên VM (giảm ~13% ms/khung so chunk 4). Bench lại 2026-12-19 (lib AVX2 build lại từ commit ghim vì lib cũ AVX-512 SIGILL trên host hiện tại, 6 câu phoneme, giọng Lan Anh, seed 42, 1+1 luồng poll=0 overlap=0): f16/chunk4 39,48 ms/khung RTF 0,494, q8_0/chunk4 33,39 RTF 0,417 (−15,4%); lượt xen kẽ chunk 4/8/16 trung vị 40,80/42,18/40,89 ms/khung — VM dùng chung đang có việc song song nên nhiễu lớn, không phân biệt được chunk, cần đo nhiệt trên iPhone để chốt. Cùng 362 khung / 155.520 mẫu câu mẫu ở mọi chunk, đỉnh q8_0 0,440 ⇒ tiếng không đổi theo chunk.
- Branch `feat/donglao-coreml` rebase từ main `ee99f7c` (ViPocket fp32 1.3.1380 nguyên, không đụng): cherry-pick riêng hai commit DongLao, xung đột duy nhất CHANGELOG (DongLao 1.3.1380 → 1.3.1382). Chưa push, chưa CI lượt này — chờ gộp phần CoreML decoder rồi mới push/dispatch một thể.
- Chưa build tại chỗ (Linux, không Xcode) — chỉ kiểm `check_architecture.py` PASS; chưa thử trên iPhone thật (nhiệt q8_0 + chunk 16 khi đọc dài, chất lượng q8_0 so f16).

## [1.3.1382] - 2026-12-19

### feat: trình đọc offline DongLao Việt–Anh — GGUF f16 81,0 MB tải về, 40 giọng preset, 1+1 luồng tắt spin

- Anh Bửu test ViPocket fp32 "cũng tạm đấy", chốt chưa gộp main và "làm thêm donglaotts vào nhánh này thử xem" ⇒ thêm trình đọc `tool = "donglao"` cạnh ViPocket; 2026-12-19 cherry-pick riêng hai commit DongLao lên main (ViPocket fp32 1.3.1380) thành branch `feat/donglao-coreml`, đánh lại số 1.3.1382 (sau parity ViPocket 1.3.1381 trên main). Đường chạy chọn GGUF/C++ thay ONNX: tải ~81,0 MB thay ~152,6 MiB, RAM tác giả đo ~104 MiB thay 434 MiB+, một file mmap thay 9 file external-data, vòng sinh/EOS/decoder đã có trong C API. Bản f16 trước để tách chất lượng model khỏi lượng tử hoá q8_0 (60,4 MiB, để sau nếu nhiệt ổn).
- Runtime đóng gói dynamic `DongLao.xcframework` theo khuôn AudioCpp: CI `build_donglao_ios.sh` fetch DongLaoAI/donglao-tts tại commit ghim `e83aaef` (`donglao_ref.txt`), cmake iOS arm64 CPU-only, chỉ build target `dtts_c`, gỡ `frontend.cpp` khỏi bản clone, exported symbols list đúng 11 `dtts_*` để ggml không đụng AudioCpp, cache trong `build-ipa.yml`, `Vendor/DongLao/` gitignore. Swift `import DongLao` bọc `#if canImport(DongLao)`.
- Engine `DongLaoTTSService` conform `LocalTTSEngine` qua `PiperSynthesisCoordinator`, chữ qua `OfflineTTSTextPipeline` profile `.dongLao` (bilingual, tiếng Anh native, số trong câu Việt đọc tiếng Việt, phiên âm Nhật riêng, từ điển chung vẫn áp; không từ điển riêng lượt này), phoneme bằng `SeaG2P` + `sea_g2p.bin` dùng chung VieNeu rồi `dtts_ids_from_phonemes`, chunk ≤180 ký tự. Options bắt buộc `lm_threads=1, dec_threads=1, poll=0` tắt spin, mmap, KV f16, QoS userInitiated, seed cố định, log RTF native/nhiệt/dropped phoneme. Model không có `length_scale`: WAV luôn 1,0×, tốc độ nghe áp ở playback.
- Model `student-f16.gguf` 81.035.584 byte, SHA-256 `c90f1b21…`, tải thẳng kho gốc `DongLao/DongLao-TTS-v1-f16-gguf` commit ghim `6aefe8bb` qua `ModelDownloadCenter` (đích `donglao-model`, xếp hàng sau VieNeu vì cùng ghi `sea_g2p.bin`, kiểm kích thước + SHA-256) — lệch tạm thời khỏi quy ước kho dữ liệu app như ViPocket, chờ chép vào `tts/donglao/` của `TangCongCacData`. Không encoder clone 312 MiB, không commit weights.
- 40 giọng preset catalog nhúng (mặc định Lan Anh), file `.npy` tải lười từng giọng từ GitHub DongLaoAI tại commit ghim, parser kiểm header và transpose `fortran_order` sang row-major. Màn chọn giọng khuôn chung `TTSVoiceListRow`: hai tầng tải model/giọng, thử giọng, xoá model, chọn giọng dự phòng qua cùng sheet.
- Chưa build tại chỗ (Linux, không Xcode) — chỉ kiểm `check_architecture.py` PASS và CI Build Unsigned IPA; chưa thử trên iPhone thật (tốc độ/nhiệt ARM, phoneme parity SeaG2P Swift so sea-g2p gốc, chất lượng 40 giọng). Đo trước trên máy phát triển bản q8_0 1+1 luồng poll=0: RTF 0,229, 0,267 CPU-giây/giây tiếng.

## [1.3.1381] - 2026-12-19

### feat: ViPocket đủ đường từ điển phiên âm riêng + vá lỗi model, dung lượng, huỷ tổng hợp

- Anh Bửu nêu đích danh: bôi đen một từ trong truyện › **Phiên âm** chưa lưu được vào từ điển riêng ViPocket (popup Lưu không có mục ViPocket, trình đọc đang là ViPocket lại tích sẵn NghiTTS), và chưa có màn sửa từ điển riêng. Nay đủ đường như vtts: `PhoneticDictionaryWriter.Target.viPocket`, mục đích lưu "ViPocket" sau vtts + tích sẵn khi trình đọc đang dùng là ViPocket, màn `ViPocketPhoneticDictionaryView` (tìm, nạp 100/lượt, chạm sửa, xoá/vuốt, "+", Nhập/Xuất/Xoá tất cả, công tắc Áp dụng đầu trang) mở từ hàng "Từ điển phiên âm ViPocket · Bật ›" ở Cài đặt TTS + Giọng dự phòng, nhập file `PhoneticDictionaryImporter.importViPocket`, chip gợi ý badge VIP (nhấn giữ xoá đúng kho) ở sheet Thêm từ / Sửa từ.
- Cách đọc từ điển ViPocket không còn chèn nguyên văn: qua bước mã hoá engine (gỡ gạch nối âm tiết Việt, đơn vị công nghệ, sound-tag, gấp macron āīūēō như VieNeu) và chữ số trong cách đọc chuẩn hoá số — trước đây tokenizer bỏ cả token có gạch nối/chữ số nên cách đọc tự thêm không nghe được. Đoạn rỗng sau pipeline (chỉ sound-tag/URL/ký hiệu) trả im lặng như Piper thay vì tổng hợp dấu chấm.
- `sea_g2p.bin` dùng chung: xoá VieNeu Nano giữ file khi còn model ViPocket đúng kích thước; lượt tải ViPocket tính vào `isVieNeuBusy` (xếp hàng + chặn xoá dữ liệu VieNeu giữa lượt). Model/`sea_g2p.bin` sai kích thước thì tải lại (predicate chung `needsModelDownload`/`needsG2PDownload` cho nhãn dung lượng lẫn lượt tải), file fp16/int8 cũ dọn ở mốc warm-up khi fp32 đã đủ. Xoá model ViPocket: đang đọc bằng ViPocket (chính/dự phòng) thì dừng phiên, chờ nhả session ngoài main rồi mới xoá file, bỏ tiếng đệm. Lỗi thiếu bộ phiên âm gọi đúng tên `dictionaryMissing` thay vì báo thiếu model.
- Huỷ giữa chừng cắt được lượt tổng hợp: bỏ `Task.detached` trong `ViPocketTTSService` (detached không thừa hưởng huỷ), chạy thẳng trên task coordinator như vtts, kiểm huỷ giữa chunk; nhả session xếp ngoài main không chặn UI. Khoá tổng hợp gắn `vipocket-fp32`. Hàng tóm tắt giọng tự cập nhật khi tải/xoá nền. Màn Dung lượng có dòng "ViPocket · model" (`TTS/ViPocket`), nhãn từ điển thêm ViPocket. Chữ help âm lượng/tốc độ/sheet chọn giọng nêu ViPocket và sea_g2p.bin 62,8 MB khi máy chưa có.
- Chưa build tại chỗ (Linux, không Xcode) — chỉ kiểm `check_architecture.py` và CI Build Unsigned IPA trên main; chưa thử trên iPhone thật (bôi đen thêm phiên âm, màn từ điển, xoá model lúc đang đọc).


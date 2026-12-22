# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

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

## [1.3.1380] - 2026-12-19

### feat: gộp ViPocket fp32 vào main, model tải từ kho dữ liệu app

- Anh Bửu test fp32 "cũng tạm đấy" và chốt gộp ViPocket vào main, đưa dữ liệu lên HF trước; DongLao ở lại branch `feat/vipocket-tts`, không vào main. Ba commit ViPocket (1.3.1377–1379) cherry-pick lên main, diff không chứa DongLao.
- Model fp32 40,0 MB (41.953.251 byte, SHA-256 `9bb64de4…`) đã tải lên kho dữ liệu app `raikiri1498/TangCongCacData` tại `tts/vipocket/vipocket_tts_v1_fp32.onnx`, commit kho `302ec18e`; `ViPocketModelStore.modelDownloadURL` đổi từ kho gốc `mahpaoh/ViPocket-TTS-v1` sang `AppDataRepository.url(path:revision:)` ghim commit kho đó, vẫn kiểm kích thước + SHA-256 trước khi nhận. Máy đã tải fp32 từ nguồn cũ không phải tải lại (cùng file, cùng SHA-256).
- Chưa build tại chỗ (Linux, không Xcode) — chỉ kiểm `check_architecture.py` và CI Build Unsigned IPA trên main.

## [1.3.1379] - 2026-12-18

### fix: ViPocket đổi model fp16 sang fp32 thử chất lượng

- Anh Bửu test bản 1.3.1378: fp16 ổn hơn int8 nhưng nghe ở 1,5× vẫn mất chữ, hỏi còn chất lượng hơn fp16 không và chốt "Thử bản fp32 đi muse" ⇒ đổi model tải về từ fp16 20,2 MB sang **fp32 40,0 MB** (41.953.251 byte, SHA-256 `9bb64de4…`, đối chiếu LFS oid của kho gốc `mahpaoh/ViPocket-TTS-v1` tại cùng commit ghim `5f68276d`). Chỉ đổi độ chính xác trọng số để so chất lượng thuần, không đổi cách tăng tốc (`length_scale = 1/tốc độ`) trong lượt này; chưa đo RTF fp32.
- Máy đã tải fp16/int8: `isInstalled` chỉ nhận file fp32 đúng kích thước nên app báo chưa tải và tải bản mới; tải + kiểm SHA-256 xong thì `removeLegacyModel()` xoá cả hai file cũ (xoá hỏng chỉ ghi log). Nút xoá giọng xoá cả ba file, không đụng `sea_g2p.bin` dùng chung VieNeu. Khoá tổng hợp đổi tiền tố `vipocket-fp32` để không phát lại tiếng đệm của bản cũ. Mọi nhãn dung lượng đổi 20,2 → 40,0 MB.
- Chưa build tại chỗ (Linux, không Xcode) — chỉ kiểm `check_architecture.py` và CI Build Unsigned IPA; chưa thử trên iPhone thật (chất lượng fp32 so fp16, mất chữ ở 1,5×, nhiệt khi đọc dài).

## [1.3.1378] - 2026-12-18

### fix: ViPocket đổi model int8 sang fp16, màn chọn giọng đồng bộ khuôn chung

- Anh Bửu test bản 1.3.1377: "Int8 dở quá, q cho chạy nhanh tí thì nghe ko rỏ nữa" ⇒ đổi model tải về từ int8 12,3 MB sang **fp16 20,2 MB** (21.201.948 byte, SHA-256 `0fadb852…`, đối chiếu LFS oid của kho gốc `mahpaoh/ViPocket-TTS-v1` tại cùng commit ghim `5f68276d`). Đo trên máy phát triển fp16 1 luồng RTF 0,064 (int8 0,057) — vẫn mát máy. Tốc độ mặc định giữ nguyên: chưa chỉnh thì 1,0×, `length_scale = 1/tốc độ` nên ở 1× đúng 1,0; tăng tốc là lựa chọn của người dùng, model nhỏ đọc nhanh thì mất rõ chữ.
- Máy đã tải bản int8: `isInstalled` chỉ nhận file fp16 đúng kích thước nên app báo chưa tải và tải bản mới; tải + kiểm SHA-256 xong thì `removeLegacyModel()` xoá file int8 cũ (xoá hỏng chỉ ghi log). Nút xoá giọng xoá cả hai file, không đụng `sea_g2p.bin` dùng chung VieNeu. Khoá tổng hợp đổi tiền tố `vipocket-fp16` để không phát lại tiếng đệm của bản int8.
- Màn chọn giọng ViPocket viết lại theo khuôn chung NghiTTS / vtts / Siri: hàng `TTSVoiceListRow` (nút tròn 36 pt ⬇ tải / ■ huỷ tải kèm tiến độ theo byte / ▶ thử giọng, badge Nhẹ, ✓, 🗑 cuối hàng + nhấn giữ "Xoá giọng", thân hàng mờ khi chưa tải), nhóm "Giọng trên máy", hàng kính `glassSheetRows`, ô tìm lọc theo tên giọng + mục không khớp, toast khi xoá xong / lỗi xoá, thử giọng qua `TTSVoicePreviewToggle` (báo khi truyện đang phát). Bỏ hàng tự chế cũ (nút "Tải" đặc, icon play/checkmark/trash rời, mục mô tả riêng).
- Chưa build tại chỗ (Linux, không Xcode) — chỉ kiểm `check_architecture.py` và CI Build Unsigned IPA; chưa thử trên iPhone thật (chất lượng fp16 so int8, nhiệt, màn chọn giọng mới).

## [1.3.1377] - 2026-12-18

### feat: trình đọc offline ViPocket Việt–Anh — model VITS int8 12,3 MB tải về, một giọng cố định, 1 luồng ORT

- Anh Bửu duyệt tích hợp ViPocket-TTS-v1 sau khi nghe thử và so hiệu năng/nhiệt với DongLao + VieNeu (ưu tiên không nóng máy): đo trên máy phát triển int8 1 luồng RTF 0,057, 0,057 CPU-giây/giây tiếng.
- Trình đọc mới `tool = "vipocket"` trong menu Trình đọc (Cài đặt TTS) và Giọng dự phòng: `ViPocketTTSService` conform `LocalTTSEngine`, qua `PiperSynthesisCoordinator`, chữ qua `OfflineTTSTextPipeline` profile `.viPocket` (tiếng Anh đọc native từng từ, số đọc tiếng Việt, phiên âm tiếng Nhật riêng, từ điển phiên âm riêng `phien-am-vipocket.plist` + công tắc Áp dụng, bước mã hoá bù đơn vị công nghệ/tiền k/C++/sound-tag/gỡ gạch nối âm tiết Việt). Thêm vào cả cặp `isExtensionTool`/`isLocalEngine`, `localEngine`, khoá tốc độ/cao độ/giọng/chunk riêng, giọng theo truyện, âm lượng offline riêng, fingerprint dự phòng + `TTSSettingsSnapshot`.
- Phonemizer port Swift từ frontend TS `vipocket-frontend-v1.0.1` (bản đi kèm model đã train): tra `sea_g2p.bin` dùng chung với VieNeu theo ngữ nghĩa common-trước + ép tiếng Anh homograph thanh phi-ngang (`SeaG2P+ViPocket`, không đụng đường VieNeu), adapt thanh điệu/phụ âm đầu, acronym/compound, chunk trần 240 phoneme/240 ký tự, encode vocab 84 token add_blank theo unicode scalar. Lệch có chủ đích: phoneme lạ bỏ + đếm log thay vì ném lỗi giữa chương; không trần 10.000 ký tự.
- Engine ONNX int8+fp16, 1 luồng intra-op, tắt spinning, QoS userInitiated, scales `[0.667, 1/tốc độ, 0.45]`, tự đọc nhanh kẹp 1,0–2,0×, 24 kHz, kéo mức +7 dB ghìm đỉnh 0,95. Tải qua `ModelDownloadCenter` (đích `vipocket-model`, xếp hàng sau lượt VieNeu vì cùng ghi `sea_g2p.bin`, huỷ được), kiểm kích thước + SHA-256, sheet Giọng đọc có nút tải/huỷ/xoá model.
- Nguồn model tạm tải thẳng kho gốc `mahpaoh/ViPocket-TTS-v1` tại commit ghim `5f68276d` vì file chưa có trong kho dữ liệu app `raikiri1498/TangCongCacData` và lượt này không có quyền ghi kho — lệch tạm thời khỏi quy ước 1.3.1256, cần chép vào `tts/vipocket/` rồi đổi URL + ghim commit kho.
- Để sau: màn sửa từ điển phiên âm riêng + mục đích lưu "ViPocket" ở sheet thêm từ (từ điển chung vẫn áp), port frontend Rust v2.1 (số tiếng Anh), phân loại dung lượng riêng (thư mục `TTS/ViPocket` tạm vào nhóm Khác của TTS).
- Chưa build tại chỗ (Linux, không Xcode) — chỉ kiểm `check_architecture.py` PASS và CI Build Unsigned IPA; chưa thử trên iPhone thật (tốc độ/nhiệt/mức tiếng/ngữ điệu truyện dài chưa chứng minh trên máy).

## [1.3.1376] - 2026-12-16

### feat: mục lục gọn — tên chương 14pt ở Reader và truyện tranh, chip nhỏ hơn, mục lục sheet nghe có ô tìm kèm nút đảo và viên số chương

- Anh Bửu duyệt mockup: "giảm size tên chương trong mục lục reader, reader truyện tranh bằng size tên chương trong mục lục sheet nghe truyện", "giảm size các chip mục ghi chú dấu trang nữa", "bỏ phần Mục lục (xxx chương) trong mục lục sheet nghe truyện", "nút đảo sắp xếp vào search như mục lục của reader", "hiển thị badge số chương ở dưới badge ext".
- Tên chương + số thứ tự của mục lục Reader và truyện tranh: `.body` (17pt) → 14pt như sheet nghe, chung hằng `ChapterOrdinalLabel.compactRowFont` (sheet nghe dùng lại hằng này). Mục lục Chi tiết / tập phim / trang diễn đàn giữ `.body`.
- `ChapterTOCTabChip` (Mục lục / Dấu trang / Ghi chú, cả chip Mục lục của truyện tranh): chữ 15 → 13pt, cao 32 → 28, đệm ngang 12 → 10; badge 12 → 11pt, tối thiểu 18 → 16.
- Mục lục sheet nghe (`TTSQuickChapterListSheet`): bỏ `ChapterTOCPanelHeader` (hàng "Mục lục (N chương)" + ↓↑); ô tìm có nút ⇅ thế chỗ kính lúp, chữ gợi ý "Tìm kiếm N chương" như Reader. Header bìa thêm viên "≡ N chương" dưới viên tiện ích, cùng kiểu viên tiện ích (anh chọn); 0 chương ⇒ không hiện.
- Chưa build tại chỗ (Windows), chỉ kiểm qua CI; chưa thử trên máy.

## [1.3.1375] - 2026-12-16

### fix: dải lỗi — nút mở trình duyệt và nút thử lại cùng cỡ, thẳng hàng

- Anh Bửu (ảnh màn xem phim, khung "Lỗi tải thông tin phim"): "nút mở brower và reload chỗ lỗi bị lệch".
- Nguyên nhân: la bàn `ErrorLinkButton(style: .icon)` có khung 36×36, ↻ là `arrow.clockwise.circle.fill` cỡ `.title3` không khung; dải lỗi màn xem phim canh `.top` ⇒ ↻ cao hơn la bàn ~6 pt, một nút đặc một nút viền.
- Thêm `ErrorRetryIconButton` (Common/ErrorLink): icon viền `arrow.clockwise.circle` 17pt nửa đậm, khung 36×36 như la bàn. Dùng ở dải lỗi thông tin phim (bỏ canh `.top`, canh giữa theo khối chữ) và hai dải lỗi cùng cặp nút ở Chi tiết (bình luận, gợi ý).
- Chưa build tại chỗ (Windows), chỉ kiểm qua CI; chưa thử trên máy.

## [1.3.1374] - 2026-12-16

### fix: sheet tải mở từ mục lục truyện tranh và sheet Tất cả tập của phim không còn tự đóng

- Anh Bửu: "sheet tải của truyện tranh cũng bị lỗi tự đóng khi mở từ mục lục".
- Truyện tranh: cờ mở sheet tải (nút "Tải xuống N chương") nằm trong `ComicChapterListSheet` như "Chương đã tải" trước 1.3.1369. Gộp hai sheet con thành một cờ `ComicChapterListSheet.ChildSheet` giữ ở `ComicReaderView`, trình bày ở gốc nội dung sheet mục lục qua `comicChapterListChildSheet` (thay `comicDownloadedChaptersSheet`); mục lục chỉ gọi `onOpenChildSheet`.
- Phim: sheet "Tất cả tập" có cùng khuôn (cờ sheet tải trong sheet, sheet tự ép `.preferredColorScheme(.dark)`) ⇒ sửa luôn: một cờ `VideoWatchEpisodeSheet.ChildSheet` ở `VideoWatchEpisodeStrip`, trình bày qua `videoEpisodeChildSheet` (thay `videoDownloadedEpisodesSheet`).
- Nguyên nhân suy từ code (mục lục Reader giữ cờ trong sheet mà chạy được; khác ở chỗ sheet mục lục truyện tranh / "Tất cả tập" ép màu tối), chưa xác nhận trên máy. Log `📁 [ComicTOC]` / `📁 [VideoEpisodes]` lúc mở / đóng sheet tải.
- Chưa build tại chỗ (Windows), chỉ kiểm qua CI.

## [1.3.1373] - 2026-12-16

### feat: mục lục truyện tranh — chip Mục lục có badge số chương, nút đảo thay kính lúp, viên chương đang đọc bên trái và nút lên đầu / xuống cuối

- Anh Bửu: "Làm mục lục truyện tranh giống vậy luôn" (theo mục lục Reader 1.3.1371–1372).
- Một chip "Mục lục" (truyện tranh không có Dấu trang / Ghi chú) có badge góc trên phải = số chương đọc được (không tính dòng nhóm); bỏ hàng "Mục lục (N chương)"; ô tìm có nút ⇅ thế chỗ kính lúp.
- Đáy danh sách: viên về chương đang đọc ở góc trái (mới với truyện tranh — chỉ hiện khi hàng chương đang mở đã cuộn khuất; chạm lúc đang tìm ⇒ xoá chữ tìm rồi cuộn khi hàng dựng xong), góc phải cột dọc ⤒ lên đầu / ⤓ xuống cuối các hàng đang hiện (đang tìm ⇒ đầu / cuối kết quả). Log `📚 [ComicTOC]`.
- Tách hai mảnh dùng chung ở `Common/ChapterTOCPanel/`: `ChapterTOCTabChip` (chip + badge) và `ChapterTOCJumpButtons` (cột ⤒ ⤓); mục lục Reader chuyển sang dùng chúng, không đổi giao diện.
- Phần mới của truyện tranh ở `ComicChapterListSheet+TOCNavigation.swift`. `ui-conventions.md`, `comic-video.md` ghi luật.
- Chưa build tại chỗ (Windows), chỉ kiểm qua CI; chưa thử trên máy.

## [1.3.1372] - 2026-12-16

### fix: mục lục Reader — viên lỗi cập nhật mục lục dời lên hàng nút header

- Anh Bửu: "Dời viên lỗi lên hàng nút của header". Ở 1.3.1371 viên đỏ "↻ Lỗi | 🧭" đứng cuối hàng chip: truyện đã lưu có ba chip (Mục lục, Dấu trang, Ghi chú) + viên ⇒ ~400 pt, quá bề ngang panel (~342 pt trên máy 393 pt) ⇒ chip bị co chữ.
- Viên nay ở hàng nút header cạnh bìa, ngay trước cụm nút kệ · chương đã tải · dịch lại · cập nhật (`tocRefreshErrorPill`, khung cao 32 như các nút cạnh nó). Hàng nút + viên ~230 pt, vừa cột chữ cạnh bìa kể cả máy 375 pt.
- Hàng chip bỏ chiều cao cố định 36 (chỉ còn để giữ chỗ cho viên), đệm trên 14 để chip đứng đúng chỗ cũ và chừa chỗ badge.
- Chưa build tại chỗ (Windows), chỉ kiểm qua CI; chưa thử trên máy.

## [1.3.1371] - 2026-12-16

### feat: mục lục Reader — số chương thành badge góc chip, nút đảo thay kính lúp, viên chương đang đọc sang trái và nút lên đầu / xuống cuối

- Anh Bửu duyệt mockup bản 2: "Thêm badge số chương vào chip mục lục", "Bỏ header của tab mục lục, cho nút đảo thứ tự vào ô tìm kiếm", "nút đảo thế chỗ nút kính lúp ấy, kiểu B để tiết kiệm diện tích", "chuyển nút nhảy đến chương đang đọc qua trái, thêm 2 nút top/down bên phải", "nút top/down hàng dọc".
- Hàng chip: số đếm là badge góc trên phải chip (Mục lục = số chương, Dấu trang, Ghi chú; số 0 không badge), cùng màu chip — chip đang chọn màu nhấn, chip khác màu phụ. Badge nền đặc dưới lớp màu nhấn mờ (luật `WHITE_TINT_FILL`). Truyện chưa lưu vẫn có chip Mục lục. Viên đỏ "↻ Lỗi | 🧭" dời về cuối hàng chip; hàng cao cố định 36.
- Bỏ hàng "Mục lục (N chương)" của mục lục Reader; ô tìm ngay dưới hàng chip, nút ⇅ thế chỗ kính lúp (`ChapterTOCSearchField.sortToggle`). Mục lục Chi tiết, truyện tranh, sheet nghe… giữ `ChapterTOCPanelHeader`.
- Đáy danh sách: viên về chương đang đọc sang góc trái (`ChapterTOCCurrentChapterPill.edge`, vẫn chỉ hiện khi chương đó cuộn khuất); góc phải cột dọc ⤒ lên đầu / ⤓ xuống cuối mục lục (đang tìm ⇒ đầu / cuối kết quả), nạp trang đích trước khi cuộn, luôn có mặt khi có chương, neo đĩa nghe. Lề dưới danh sách tăng theo cột nút.
- Phần mới ở `ReaderChapterListView+TOCHeader.swift` (chip chuyển từ `+Annotations`). `ui-conventions.md` ghi luật.
- Chưa build tại chỗ (Windows), chỉ kiểm qua CI; chưa thử trên máy.

## [1.3.1370] - 2026-12-16

### fix: sheet Tất cả tập của phim — màn Tập đã tải mở từ nút 📁 không bị tự đóng như mục lục truyện tranh

- Anh Bửu: "Sửa luôn phim đi" — sau bản 1.3.1369 sửa màn Chương đã tải của mục lục truyện tranh mở lên rồi tự đóng.
- Sheet "Tất cả tập" (`VideoWatchEpisodeSheet`) mở "Tập đã tải" theo đúng kiểu đã lỗi ở truyện tranh: cờ `managedBook` nằm trong sheet "Tất cả tập" và sheet con tự ép `.preferredColorScheme(.dark)` lần nữa. Chưa có báo lỗi từ máy; sửa phòng trước cho cùng cấu trúc.
- Sửa: cờ `downloadedEpisodesBook` giữ ở `VideoWatchEpisodeStrip` (ngoài cây sheet "Tất cả tập", xoá khi sheet đó đóng); nút 📁 gọi `onOpenDownloadedEpisodes`; sheet gắn ở gốc nội dung sheet "Tất cả tập" bằng `videoDownloadedEpisodesSheet`, bỏ `preferredColorScheme`, phần hệ thống trong màn dùng `environment(\.colorScheme, .dark)`. Sheet tải nhiều tập giữ nguyên.
- Log `📁 [VideoEpisodes] Mở / Đóng Tập đã tải`.
- Chưa build tại chỗ (Windows), chỉ kiểm qua CI; chưa thử trên máy.

## [1.3.1369] - 2026-12-16

### fix: mục lục truyện tranh — màn Chương đã tải không còn mở lên rồi tự đóng

- Anh Bửu: "mở chương đã tải từ mục lục truyện tranh thì bị lỗi mở lên nó tắt sheet chương đã tải".
- Nguyên nhân (suy từ code, chưa thử máy): mục lục Reader mở cùng màn mà chạy được, mục lục truyện tranh khác đúng hai chỗ — cờ mở nằm trong `ComicChapterListSheet` (cây của sheet mục lục) và sheet con tự ép `.preferredColorScheme(.dark)` lần nữa (sheet mục lục đã ép tối).
- Sửa: cờ `showsDownloadedChapters` giữ ở `ComicReaderView` (ngoài cây sheet mục lục, xoá khi mục lục đóng); nút 📁 gọi `onOpenDownloadedChapters` qua `ComicChapterListHost` (không tính vào `==`); sheet gắn ở gốc nội dung sheet mục lục bằng `comicDownloadedChaptersSheet` (`ComicChapterListSheet+Download.swift`), bỏ `preferredColorScheme`, phần hệ thống trong màn dùng `environment(\.colorScheme, .dark)`.
- Log `📁 [ComicTOC] Mở / Đóng Chương đã tải` — còn lỗi thì bật Ghi log rồi gửi đoạn này.
- Chưa build tại chỗ (Windows), chỉ kiểm qua CI; chưa thử trên máy.

## [1.3.1368] - 2026-12-16

### feat: mục lục truyện tranh — nút Chương đã tải ở header, nút Tải xuống N chương ở đáy như mục lục Reader

- Mục lục màn đọc truyện tranh: nút ⤓ "Tải ảnh offline" ở header đổi thành 📁 "Chương đã tải" (màn `DownloadedChaptersView` nền tối, mốc "Chọn N chương trước" = chương đang mở; chỉ hiện khi truyện đã lưu, có nguồn còn cài, không nhập từ file).
- Đáy danh sách có nút "Tải xuống N chương" (N = chương chưa có ảnh trên máy, không tính dòng nhóm; tải hết ⇒ "Đã tải hết M chương", mờ) mở sheet tải như trước.
- Phần mới ở `ComicChapterListSheet+Download.swift`.
- Chưa thử trên máy; build chỉ kiểm qua CI.

## [1.3.1367] - 2026-12-16

### feat: Chương đã tải — nút chọn các chương trước chương đang đọc để xoá (truyện chữ, truyện tranh)

- Dòng mới cố định dưới tóm tắt: "Đang đọc: <tên chương>" + nút "Chọn N chương trước" ⇒ vào chế độ chọn với các chương đã tải có chỉ số nhỏ hơn chương đang đọc (mục lục đảo ngược cũng vậy); xoá vẫn qua nút đỏ ở đáy, hỏi lại, bỏ tích được. Không có chương nào trước ⇒ "Không có chương đã tải nào trước chương đang đọc".
- Mốc: mở từ mục lục Reader ⇒ chương đang mở của Reader; từ sheet nhấn giữ ⇒ tiến độ đã lưu. Tên chương đang đọc lấy theo mục lục (`DownloadedChapterCoordinator.listing(currentIndex:)`). Phim không có dòng này.
- Chưa thử trên máy; build chỉ kiểm qua CI.

## [1.3.1366] - 2026-12-16

### feat: màn Tập đã tải cho phim — xoá bản tải từng tập, nhiều tập hoặc tất cả như Chương đã tải

- Ô đỏ "Xoá bản tải" (huỷ tải rồi xoá cả thư mục phim) của sheet nhấn giữ đổi thành ô "Tập đã tải" (dòng phụ "5 tập · 2,3 GB") mở màn quản lý; phim mất nguồn vẫn có ô để dọn dung lượng, phim nhập từ file không có.
- Sheet "Tất cả tập" ở màn xem: nút 📁 cạnh nút đổi kiểu mở màn "Tập đã tải" (nền đen), đáy sheet có nút "Tải xuống N tập" (N = tập chưa tải; tải hết ⇒ "Đã tải hết M tập" mờ) mở sheet tải nhiều tập như viên "Tải".
- Màn dùng chung với "Chương đã tải" (`DownloadedChaptersView` đổi chữ theo loại): mỗi tập một hàng "720p · 450 MB" + 🗑, tập tải dở "Tải dở · 120 MB" (xoá được), tập đang tải "Đang tải" (không chọn / xoá được); chọn nhiều, nhấn giữ chọn cả đoạn, nút đỏ đáy hỏi lại.
- `DownloadedEpisodeCoordinator`: đang tải phim không chặn xoá tập khác, đang xuất video thì chặn; tập đang phát từ bản tải ⇒ trình phát chuyển trực tuyến trước khi xoá (`VideoPlaybackSession.releaseOfflineCopies`). Xoá nhiều tập qua `VideoOfflineLibrary.deleteEpisodes`; bỏ `deleteAll` và `VideoDownloadsActionRow`.
- Chưa thử trên máy; build chỉ kiểm qua CI.

## [1.3.1365] - 2026-12-16

### fix: Chương đã tải — chặn đọc chữ chương đã đục lỗ, ẩn lối vào khi tiện ích nguồn đã gỡ

- `BookBinManager.readChapterContent(s)` coi đoạn có **bất kỳ** byte 0 là "chương đã bị xoá" (trước chỉ xét byte đầu): chỉ phần thẳng khối 4 KB được đục nên đầu / đuôi chương đã xoá còn chữ cũ, đọc trúng giữa lúc xoá có thể ra chữ lẫn NUL.
- Ô "Chương đã tải" ở sheet nhấn giữ và nút 📁 của mục lục Reader ẩn khi tiện ích nguồn đã gỡ (xoá xong không tải lại được); ô ẩn khi file `.bin` ≤ 4 KB (khối đuôi lẻ còn lại sau "Xoá tất cả").

## [1.3.1364] - 2026-12-16

### feat: màn Chương đã tải — xoá bản tải từng chương, nhiều chương hoặc tất cả (truyện chữ, truyện tranh)

- Hai lối vào: ô "Chương đã tải" ở sheet nhấn giữ (truyện chữ / tranh có nguồn, còn bản tải; dòng phụ = dung lượng / số chương) và nút 📁 ở đầu mục lục Reader (thay nút ⤓). Nút tải cả truyện xuống đáy mục lục Reader: "Tải xuống N chương" (N = chương chưa tải), tải hết ⇒ "Đã tải hết M chương" mờ; bấm mở đúng sheet tải cũ.
- Màn mới (`DownloadedChaptersView`): chỉ chương đã tải, tìm, tóm tắt "320 / 445 chương · 8,4 MB", mỗi hàng dung lượng + 🗑 (xoá ngay, cũng vuốt trái). "Chọn" ⇒ ô tròn, Chọn hết / Xong, nhấn giữ chọn cả đoạn; nút đỏ đáy "Xoá N chương · dung lượng" hoặc "Xoá tất cả N chương" (hỏi lại). Truyện đang có tác vụ tải / xuất ⇒ từ chối, toast.
- Xoá = chương vẫn ở mục lục (mở lại tải lại từ nguồn, tiến độ giữ). Truyện chữ (`DownloadedChapterCoordinator`): flush ghi chờ ⇒ bỏ cờ đã tải một transaction (`ChapterStore.markChaptersUncached`) + bỏ bản RAM ⇒ đục lỗ `F_PUNCHHOLE` đoạn của chương đã xoá trừ đoạn còn dùng (`FileHolePunchEngine`, `BookBinManager.punchHoles`) — offset không dời nên Reader / TTS / tải lẻ đang chạy không lệch; vùng đã đục đọc ra byte 0 ⇒ `readChapterContent(s)` báo "chương đã bị xoá". Truyện tranh: xoá thư mục ảnh của chương (`ComicOfflineStore.deleteChapters`).
- `ChapterDownloadEventCenter` thêm chiều "đã xoá bản tải" (`removedChapterIndices`): mục lục Reader, mục lục truyện tranh, tab Mục lục của Chi tiết bỏ dấu đã tải ngay.
- Chưa thử trên máy; build chỉ kiểm qua CI.

## [1.3.1363] - 2026-12-16

### fix: nút Anh không chờ dựng lại bảng vai tên / họ sau khi sửa từ điển Chung

- Lưu một từ Chung làm đổi revision của từ điển chung ⇒ lần bấm [Anh] kế tiếp từng phải chờ duyệt lại cả VietPhrase để dựng bảng vai tên / họ. Nay có bảng cũ thì trả bảng cũ ngay, bảng mới dựng ngầm cho lần bấm sau; chỉ lần bấm đầu tiên sau khi mở app phải chờ.
- Ghi chú `name-filter-engine.md` trỏ tới bản Python tham chiếu ở `Docs/Plans/local-name-filter-lac/latin-button/`.

## [1.3.1362] - 2026-12-16

### feat: nút Anh tra từ điển trước, tách họ tên dính theo vai tên / họ học từ từ điển

- `LocalNameFilterPhonetic.english(…bookId:)`: (1) cả cụm có trong từ điển của truyện (Name riêng › Chung › gốc, rồi VP) với vế Latin thật ⇒ lấy luôn (约翰·史密斯 = "John Smith"); (2) có dấu ngăn ⇒ từng mảnh tra từ điển rồi mới đoán (哈莉.奎茵 "Hali Quine" ⇒ "Harley Quinn"); (3) cụm dính ⇒ tách theo vai tên / họ, không tách được thì đoán cả cụm như cũ.
- `LocalNameFilterLatinNameRoles` (mới): học tên (nửa trái) và họ (nửa phải) từ khoá "Tên·Họ" của từ điển chung có vế đúng hai từ Latin; cụm dính chỉ tách khi nửa trái từng làm tên và nửa phải từng làm họ (汤姆克鲁斯 ⇒ "Tom Cruise", 阿尔伯塔 giữ "Alberta"). Dựng một lần mỗi khi từ điển chung đổi, trên task nền, chỉ duyệt khoá.
- Tiếng Việt lẫn trong VP: vế phải là chữ Latin (không chữ riêng tiếng Việt) và khác âm Hán-Việt (约翰 = "Ước Hàn/John" ⇒ "John").
- Đo trên VP của anh (bản Python tham chiếu): tên có dấu ngăn ra y hệt 1,5 % ⇒ 27,5 %; tên dính phiên âm ra đúng hai từ 0 % ⇒ 7,5 %; tên một từ bị tách nhầm 1,3 %.
- Bộ lọc name không đổi (vẫn tách theo từ điển) ⇒ không tăng `rulesVersion`. `DictEntryEditPhoneticButtons.transliterate` nhận thêm `bookId` từ cụm nút dịch.

## [1.3.1361] - 2026-12-16

### fix: đoán tên Latin tách được họ tên có dấu ngăn ・ ‧ - － — ． (nút Anh / Nhật và bộ lọc name)

- `LocalNameFilterProperNames.separators` thêm chấm giữa `・` `･` `‧` `∙` `⋅` `˙` `·` (U+0387), chấm toàn khổ `．`, gạch `-` `－` `‐` `‑` `–` `—` vào `·` `.` `•`. Dùng chung nút [Anh] / [Nhật] (`LocalNameFilterPhonetic`) và bộ lọc name (`properAll`). Trước đó dấu lạ đi thẳng vào mô hình đoán tên Latin ⇒ báo không đoán được (约翰－史密斯).
- Đo trên VP của anh (khoá có một dấu ngăn, nghĩa đúng hai từ Latin): `-` / `－` từ 0 % lên 91–94 % ra đúng hai từ. 11 truyện bật Latin (bản Python): đầu ra trùng từng dòng.
- `rulesVersion` 9 ⇒ gói tạm ghép lại nghĩa một lần. Độ dài name (L15) vẫn chỉ bỏ `·`.
- Họ tên dính nhau (约翰史密斯) chưa đổi: mô hình không tự nhận chỗ ngăn; tách theo từ điển làm sai tên một từ chưa có trong từ điển — chờ anh chọn hướng.

## [1.3.1360] - 2026-12-16

### fix: track webview có khoá embed thì nhúng trang ngay, không dò link 20 giây (YouTube Shorts phát được trong feed)

- `VideoSourceResolver.webviewPlan`: JSON `{data, host, embed}` có `embed` hợp lệ ⇒ trả `.embed` của trang đó luôn, bỏ lượt dò headless — đúng mục `webview` của hợp đồng tiện ích. Trước đó app bỏ qua khoá `embed`, mở trang dò link không kèm Referer, trình phát nhúng của YouTube báo lỗi 153 nhưng trang vẫn tải xong nên bộ dò chờ đủ 20 giây rồi mới nhúng ⇒ mỗi Short trong feed đứng 20 giây.
- Referer của trang nhúng: `Referer` trong header của track thắng (YouTube cần Referer = bundle id của app, Referer youtube.com bị lỗi 152-4), thiếu thì trang của `data` (URL tập theo hợp đồng), cuối cùng là host. Áp cho cả màn xem phim lẫn feed.
- URL `embed` hỏng ⇒ đi đường cũ (dò `data`).

## [1.3.1359] - 2026-12-16

### fix: chạm item short ở danh sách, Khám phá, Tìm xét dấu phim ngắn nhiều tập trước khi mở feed

- `ContentDetailRouter.openShortFeed` gọi `openShortDramaIfMarked` cho mục được chạm trước khi mở feed item.
- Trước đó chỉ `openIfVideo` xét dấu. Màn có hàng chờ (danh sách, Khám phá, Tìm) gọi thẳng `openShortFeed`, nên phim nhiều tập đã có dấu mà item ghi `type: "short"` lại mở feed item và chỉ phát tập đầu.

## [1.3.1358] - 2026-12-16

### feat: phim ngắn nhiều tập (short drama) mở feed dọc — mỗi tập một trang, tự sang tập kế, nhớ tập + giây

Plan reels đợt P6 (Docs/Plans/2026-12-16-reels-short-feed.md mục 2 + điểm 8 mục 3, anh Bửu duyệt 16/12).

- Phim mà `detail` trả `format: "short"` (loại video) mở feed dọc mỗi tập một trang (`ShortDramaFeedSource`, bỏ dòng `section`): hết tập tự sang tập kế, tập cuối thì dừng; server = server đã nhớ của phim (`videoServer.<bookId>`, chỉ đọc), chưa có ⇒ track đầu; Lưu = lên Kệ; mục lục đọc từ máy thì gần cuối làm mới một lần, chỉ nối tập nguồn thêm ở cuối.
- Tập + giây ghi Lịch sử / tiến độ qua `ShortDramaLibraryRecorder` (`Services/Books/`, khuôn `ForumNewsLibraryRecorder`): `ReadingProgressStore.checkpoint`, video `currentChapterIndex` = tập, `currentChapterPage` = giây; ghi ngay khi đổi tập / đóng feed, còn lại mỗi 10 giây; hết tập ⇒ ghi tập kế từ 0. Tạo `Book` qua `ChapterContentRepository.saveChapterList`, lên Kệ qua `BookTransactionCoordinator.setOnShelf`.
- Lối vào: Kệ / Lịch sử / Bộ sưu tập ⇒ `BookContentDestination` (dấu ghim lúc tạo) ⇒ `ShortDramaRouteView` (màn giữ chỗ đen, feed trình bày đè lên, đóng feed thì đóng luôn; máy chưa có tập ⇒ lùi về màn xem phim; mở lúc máy ngang ⇒ xin dọc). Item danh sách có dấu ⇒ `ContentDetailRouter.openShortDramaIfMarked` mở thẳng feed. Phim chưa có dấu ⇒ màn xem phim, `detail` về thì `VideoWatchHandoffHost` chuyển sang feed (lần đầu màn xem hiện thoáng qua); dấu có sẵn ⇒ `markReady` chuyển trước khi tự phát; phim đang phát ở màn xem ⇒ dừng phiên, feed mở đúng tập + giây đang xem. Không chuyển khi phim đang chạy trong phiên lúc mở màn (hub / cửa sổ nhỏ), tự sang phim đề xuất, mục playlist, hoặc feed đang mở (màn xem của nút ⓘ).
- `VideoWatchShelfAdder` ghi dấu phim ngắn nhiều tập khi chi tiết về. Lượt mở lại lúc khởi động ⇒ feed dừng sẵn (`ShortFeedModel.startsPaused`). `ShortFeedPresenter` nhận nguồn tự dựng kèm `onUserClose` / `onGiveUp`; bỏ case `ShortFeedLaunch.Mode.drama` (từng log ❌).
- Feed: slot của một trang dựng lại (ra ngoài cửa sổ, phương án dự phòng) ⇒ tua lại tới giây mở nguồn trả lúc đó (trước chỉ tua lần đầu theo id). Màn giữ chỗ đóng trong lúc dựng feed ⇒ không mở feed; chạm đúp item có dấu không mở màn xem chồng lên feed.
- Ghi chú phân hệ `.claude/rules/comic-video.md` mục Feed reels.

Chưa build (máy Windows); `check_architecture.py` PASS.


- `BookDetailLoader.fetchDetail` ghi dấu phim ngắn nhiều tập (`ShortDramaBookStore.noteDetail`) theo `context.bookId` + tiện ích của snapshot. Trước đó chỉ màn xem phim và `VideoWatchShelfAdder` ghi: Chi tiết tải chi tiết rồi ghi cache chi tiết (5 phút), chạm tập ⇒ màn xem phim dùng cache, không gọi nguồn ⇒ không có dấu ⇒ phát ở trình phát thường, không chuyển sang feed.
- Ghi chú `.claude/rules/comic-video.md` mục Feed reels theo chỗ ghi dấu mới.

Chưa build (máy Windows); `check_architecture.py` PASS.

## [1.3.1357] - 2026-12-16

### feat: feed video ngắn có hàng chờ khi chạm item short ở danh sách, Khám phá và Tìm (nối trang theo data2)

Đợt P5 của plan reels (2026-12-16): chạm item `type: "short"` của tiện ích video ở ba nhóm màn mở feed dọc với cả hàng chờ, không chỉ một video, và feed tự tải thêm đúng hợp đồng "Short video feed".

- Danh sách (tab trang chủ Khám phá, Thể loại, Xem thêm): `PaginatedNovelLoader.shortFeedCursor` (chỉ đọc) = trang kế + `data2` trang vừa tải ⇒ `.listScript`; theo luật đi tiếp của `ShortFeedPager`, không theo `canLoadMore` (luật ≥ 10 mục / trang không hợp feed); token lặp, hết trang, mục Legado ⇒ `nil`. `DiscoveryNovelsLayoutView` chặn chạm item `short` (opt-in `shortFeedSourceName`) ⇒ `ShortFeedLaunch.list` với mọi item đang hiện + cấu hình bộ lọc danh sách đang dùng (`configJson` đọc được từ ngoài). Trang toàn màn của màn xem phim (`onSelectVideo`) giữ đổi phim tại chỗ.
- Khám phá: `ExploreRenderContext.onSelectInSection` + `scoped(to:items:token:)` — chạm item mang theo section chứa nó; section tự nạp bọc bằng section gốc (còn `script`) + mọi item đã nạp + `data2` khi là section cuối xếp dọc còn cuộn tiếp. `ExploreSectionsView` mở feed bằng `ShortFeedLaunch.explore` + `exploreContinuations` (section tự nối rồi `more` kiểu `list` từ trang 1). Sửa comment cũ "short mở chi tiết như thường" ở `ExploreItem` / `ExploreSectionsView`.
- Tìm: `SearchView+ShortFeed` (mới) + một dòng `.shortFeedListContext` ở `SearchView`. Tìm một nguồn ⇒ hàng chờ là kết quả của nguồn đó, nối trang bằng `searchPaging` (`.search`, từ khoá đã tìm, trang `pagesLoaded + 1`). Tìm tất cả nguồn ⇒ chỉ item `short` cùng tiện ích với mục chạm, không tự tải thêm. Mục chạm tra theo `ExtensionItemResult.id`; không thấy ⇒ feed một video như cũ.

## [1.3.1356] - 2026-12-16

### feat: chạm item short của tiện ích video mở feed dọc (router, ContentDetailLink, ngữ cảnh danh sách)

Plan reels đợt P4.
- `ContentDetailRouter.openIfVideo`: item `type: "short"` của tiện ích loại video ⇒ feed dọc một video (`ContentDetailRouter+ShortFeed`), không mở màn xem phim. Item `short` của tiện ích truyện / tranh vẫn mở Chi tiết như cũ.
- `ShortFeedListContext` (environment, `.shortFeedListContext(_:)`): màn danh sách đặt hàm dựng `ShortFeedLaunch` ⇒ `ContentDetailLink` chạm item `short` mở feed với cả hàng chờ và nguồn nối trang. Màn chưa đặt ⇒ feed một video.
- Màn xem phim của `VideoWatchPresenter` đang mở bên dưới (`hasOpenScreen`) ⇒ mở video ngắn ở màn xem thay cho feed. Nút ⓘ của feed đóng màn xem cũ trước khi mở màn mới, nên feed nằm trên sẽ bị đóng theo.
- Không thêm `onDismiss` cho `VideoWatchPresenter`: vỏ feed tự dò màn che đóng.

## [1.3.1355] - 2026-12-16

### feat: feed video ngắn dọc (reels) — bộ máy phát, màn vuốt, TTS dừng không tắt phiên khi feed phát

Plan `Docs/Plans/2026-12-16-reels-short-feed.md` (anh Bửu duyệt 16/12), đợt P2 + P3 + P7. Feed chưa có lối mở: chỗ chạm danh sách / Khám phá / Tìm (P4–P5) và phim ngắn nhiều tập (P6) là đợt sau.

- Bộ máy `Services/Video/ShortFeed/` gồm:
  - `ShortFeedModel` và các file `+Events`, `+Prefetch`, `+Lifecycle`, `+Actions`.
  - Bộ phân giải link: mục lục → tập đầu → server đầu → `track`, không mở Chi tiết. Track `webview` chỉ phân giải khi trang hiện.
  - Bộ nối trang theo `data2` / `more`.
  - Trình phát riêng `ShortFeedPlayerPool`: tối đa 3 `AVPlayer`, hạ còn 2 khi cảnh báo bộ nhớ. Feed không bao giờ dùng `VideoPlaybackSession.shared`.
  - Tải trước tuần tự, sau 250 ms đứng yên.
- Màn `Views/VideoPlayer/ShortFeed/`:
  - Vuốt dọc; chọn trang chờ cuộn dừng 150 ms.
  - Chạm để dừng / phát; chạm đúp hoặc nút lưu ⇒ lên Kệ (`VideoWatchShelfAdder`).
  - Nút ⓘ mở màn xem phim đè lên feed.
  - Vỏ UIKit `.overFullScreen`, chỉ dọc. Tự dò màn che để dừng và phát lại.
- Không ghi gì vào thư viện khi vuốt (không `Book`, không Lịch sử, không tiến độ).
- Không màn khoá, không phát nền, không PiP; rời app / khoá màn / bị che ⇒ dừng, quay lại chỉ phát nếu trước đó đang phát.
- Phim thường ở cửa sổ nhỏ chỉ bị tạm dừng, không thu cửa sổ.
- Feed tắt tiếng không đổi phiên âm thanh.
- Ngắt âm thanh lý do `appWasSuspended` bị bỏ qua; quay lại app thì bỏ chặn ngắt chưa có lượt kết thúc.
- Đóng feed bằng lối nào cũng dọn: cờ phát, khoá màn sáng, phiên âm thanh.
- `TTSAudioSessionController.deactivateUnlessVideoPlaying`: feed đang phát (`ShortFeedPlaybackFlag`) ⇒ giữ phiên âm thanh.
- Ghi chú feed ở `.claude/rules/comic-video.md`.
- Sửa ngày entry 1.3.1354 thành 2026-12-16.

## [1.3.1354] - 2026-12-16

### feat: detail đọc type / format, nhớ sách phim ngắn nhiều tập (chuẩn bị feed reels)

- `NovelDetailResult` thêm `type`, `format` (chữ thường, rỗng = tiện ích không ghi; Legado để rỗng) — `ExtensionManager.detail()` đọc hai khoá này của `detail.js`.
- `ShortDramaBookStore` (mới, `Services/Books/`): dấu theo sách "phim ngắn nhiều tập" — `format: "short"` và loại hiệu lực là video (`type` của detail, không ghi thì loại tiện ích). `UserDefaults` khoá `shortDramaBooks` (Backup tự gói), có lock + cache so lại bản lưu như `ForumNewsBookKindStore`.
- Đi theo truyện: đổi nguồn chép / xoá dấu (`BookSourceMigrator`), xoá truyện xoá dấu (`BookStorageManager+SideData`).
- Chưa có chỗ ghi / đọc dấu: các đợt sau của feed reels (màn xem phim chuyển sang feed dọc, Kệ / Lịch sử mở thẳng feed) dùng tới. Plan feed video ngắn dọc anh Bửu duyệt 2026-12-16.
- Chưa build (máy Windows), chưa thử trên máy.

## [1.3.1353] - 2026-12-15

### fix: Html và lưu trữ của tiện ích đúng hợp đồng (String(phần tử), lỗi trong forEach, xoá QC, cacheStorage, localConfig, UA máy tính)

- `String(phầnTử)`, `"" + phầnTử`, template literal ra `phầnTử.html()` đúng hợp đồng (trước ra chuỗi wrapper `[object …]`); document cũng `html()`; danh sách = `outerHtml()` native (SwiftSoup, nối xuống dòng như jsoup) gọi một lần qua cầu nối — `els == ''` của helper `$.Q` / `$.QA` cho kết quả như cũ. Tiện ích gọi được `els.outerHtml()`. Gắn bằng JS lên prototype ở `JSHtmlBootstrapScript` (giữ chặt bằng `__htmlPrototypes`).
- `Elements.forEach` / `map` viết lại bằng JS trên `size()` / `get(i)`: lỗi ném trong callback lan ra `try/catch` của tiện ích như JS thường (trước bị `exceptionHandler` nuốt, vòng lặp chạy tiếp, script "thành công" với dữ liệu thiếu); giữ tham số `(el, i, coll)`, thêm `thisArg`, `map` trả mảng JS thật.
- Bộ xoá quảng cáo lúc parse: `ad-container`, `ad-wrapper`, `ad-box`, `ads-box`, `ad-header`, `ad-footer`, `pop-ad`, `float-ad` khớp nguyên tên lớp (`div.ad-box`), không còn xoá nhầm `read-box`, `read-container`, `thread-header`, `head-wrapper`… Phần còn lại giữ nguyên.
- `select` khi có `:nth-child(2)` mà không khớp vẫn tự nới như cũ (bỏ đi, rồi đổi `:first-child`) — anh Bửu chọn giữ vì `leech_story_ext` dùng khoảng 124 chỗ; mỗi lần nới ra kết quả ghi log `🔎 [JSDom] nth-child(2) rỗng ⇒ nới: <selector cũ> → <selector dùng>` để biết tiện ích nào nên sửa selector.
- `cacheStorage` thành kho RAM dùng chung toàn app theo tiện ích (`ExtensionCacheStorageStore`, cùng namespace với `localStorage`): detail ghi thì toc / chap đọc được; an toàn đa luồng, trần 5 MB mỗi tiện ích (quá thì bỏ mục ghi cũ nhất), mất khi tắt app, không ghi đĩa; gỡ tiện ích thì xoá. Chưa có ⇒ `null`, giá trị `""` đọc ra `""`.
- `localConfig.getItem(key, defaultValue)` / `get(key, defaultValue)`: vẫn trả giá trị tiêm (cấu hình tĩnh + giá trị người dùng), không có ⇒ `defaultValue` nếu được truyền, không thì `null`; bỏ nhánh `this[key]` (`getItem("get")` từng trả về một hàm).
- `UserAgent.system()` theo chế độ máy tính của webview tiện ích (`desktopModeOverride ?? false`, đọc qua `WebContentPolicy` lúc dựng context): bật ⇒ UA máy tính của webview (`WebUserAgent.desktop`), tắt ⇒ UA iPhone như cũ.
- `JSDom.swift` 580 ⇒ 548 dòng (dưới baseline 555): `check_architecture.py` hết vi phạm có sẵn.
- Đợt rà hợp đồng tiện ích 2026-12-16 (anh Bửu duyệt). Chưa build (máy Windows), chưa thử trên máy.

## [1.3.1352] - 2026-12-15

### fix: trình duyệt ẩn của tiện ích đúng hợp đồng (launch 30 s, setUserAgent, block regex, putVariable)

- `browser.launch(url)` không ghi timeout chờ tối đa 30 s (trước 5 s), `waitUrl` không ghi timeout chờ tối đa 15 s (trước 5 s); trang tải xong sớm vẫn trả ngay.
- `browser.launch("")` / URL không dựng được / URL không có scheme (`"undefined"`, `" "`) không còn làm sập app: trả HTML rỗng, ghi log ❌.
- `browser.setUserAgent(ua)` đặt UA thật cho WKWebView của trình duyệt đó (trước chỉ ghi log), còn hiệu lực cho các lần launch / loadHtml sau; đi qua `WebContentConfigurator` nên UA tiện ích tự khai thắng UA mobile / máy tính; chuỗi rỗng ⇒ về UA mặc định.
- `browser.block(patterns)`: chặn khi mẫu nằm nguyên văn trong URL hoặc regex khớp trọn URL (cùng luật với `waitUrl`); mỗi lần gọi thay danh sách trước (trước: so chuỗi con, cộng dồn); mẫu khớp chuỗi rỗng không chặn gì; URL bị chặn vẫn vào `urls()` như cũ (`BrowserBlockList`).
- Hẹn giờ của lượt `launch` / `loadHtml` trước không còn cắt ngang lượt sau trên cùng trình duyệt (mỗi lượt một token). Lỗi -999 (điều hướng cũ bị thay) không còn trả HTML rỗng cho lượt đang chờ; -999 không có điều hướng thay (trang gọi `window.stop()`) ⇒ kiểm lại sau 150 ms, trang đã thôi tải thì trả DOM đang có.
- Kết quả `browser.callJs` vẫn là chuỗi nguyên thuỷ (6 file tiện ích của anh `JSON.parse` / `String(...)` kết quả), nhưng gọi được `.text()`, `.html()`, `.select()`, `.selectFirst()` như HtmlElement theo hợp đồng: getter trên String.prototype chỉ trả hàm với chuỗi trùng một trong 32 kết quả `callJs` gần nhất, mọi chuỗi khác vẫn thấy `undefined`; tiện ích tự gán `String.prototype.text` thì bản của tiện ích thắng.
- `browser.getVariable(tên)` đọc kho biến của trình duyệt (trước: `callJs(tên, 0)`); trang ghi vào kho bằng `_callNativeFunction(JSON.stringify(['putVariable', tên, giá trị]))`; kho xoá mỗi lần launch / launchAsync / loadHtml, chưa có ⇒ `undefined`. Chỉ cài cho `Engine.newBrowser` (browser dự phòng `fetch` và Legado không có); hàm không ghi đè / xoá được. Code mới ở `WebViewLoader+Contract`, `WebPageVariableStore`, `BrowserBlockList`, `JSExecutor+HiddenBrowser`.
- Đợt rà hợp đồng tiện ích 2026-12-16 (anh Bửu duyệt). Chưa build (máy Windows), chưa thử trên máy — ChillAudio TTS giờ chạy với UA Chrome máy tính nó tự đặt, cần nghe thử lại.

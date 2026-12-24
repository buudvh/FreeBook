# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1421] - 2026-12-24

### feat: đóng trình duyệt vẫn tải tiếp file, theo dõi và huỷ trong hub

- Anh Bửu: "nếu đang tải file trong trình duyệt mà bấm xong thì có bị dừng ko, nếu dừng thì hãy sửa lại cho nó ko dừng, thêm vào hub để theo dõi, cho phép huỷ". Trước đây có dừng: phiên tải thuộc về màn trình duyệt, đóng màn là huỷ mọi lượt và xoá file dở. Mockup đã duyệt: https://claude.ai/artifact/PF57YR34Ekf7oHPXApoier.
- `BrowserDownloadSession` thành phiên chung của app; mỗi lượt giữ webview nguồn tới khi tải xong (trang bị chặn phát tiếng). Đóng một tab cũng không dừng lượt tải của tab đó.
- Sheet hub › "Đang chạy" và màn Thông báo có dòng cho từng file: dung lượng, phần trăm, nút Huỷ. Lượt lỗi, kể cả lượt bị cắt vì tắt app, ở lại màn Thông báo chờ "Bỏ qua".
- Tải xong lúc trình duyệt đã đóng: truyện / truyện tranh / phim vẫn tự vào Kệ. Tiện ích, giọng vtts, bản sao lưu và loại file khác trước đây bị bỏ, nay chờ ở mục "Cần xem" của hub (`BrowserDownloadHeldStore`, nút Cài / Nhập / Thêm / Lưu và ×), nút hub nháy, có toast bấm được.
- Việc xử lý file tải xong chuyển từ modifier của trình duyệt sang `BrowserDownloadProcessor` (một bộ cho cả app). Trình duyệt còn mở thì vẫn hỏi ngay trên nó như trước.
- Dọn rác bỏ qua nhóm file tạm khi trình duyệt còn file đang tải hoặc đang chờ.
- Giới hạn: tắt hẳn app thì lượt đang tải và file đang chờ bị mất (có dòng báo); iOS có thể tạm dừng lượt tải khi app ở nền. Bản Android chưa đổi. Chưa thử trên iPhone.

## [1.3.1420] - 2026-12-24

### fix: phim nhúng trang theo cài đặt tự phát và tắt tiếng khi mở phim

- Anh Bửu: "nhúng vào tắt tiếng ban đầu ko hoạt động, hơn nữa còn lỗi ko tự phát". Hai cài đặt này trước chỉ tác động lên `AVPlayer`; trang nhúng chỉ được nạp rồi để đó, mà trang phát của QMHSEX tự đặt không tự phát và có tiếng.
- `VideoEmbedMediaScript` (mới) chạy ở mọi khung của trang nhúng: tự phát video chính, tắt tiếng từ đầu theo "Tắt tiếng khi mở phim". Bật lại bằng nút loa của trang hoặc phím âm lượng; sau đó app không tự tắt lại. Áp dụng cho cả feed video ngắn (nút loa của feed nay điều khiển được trang nhúng).
- Phim nhúng đang tắt tiếng không dừng TTS / nhạc, như phim thường. Phim nhúng mở lại lúc khởi động app thì dừng sẵn.
- Trang chỉ tạo video sau khi chạm thì vẫn phải chạm: app không bấm giả vào trang vì dễ mở quảng cáo.
- Đã chạy thử script trên Chromium với ArtPlayer; chưa thử trên iPhone. Bản Android chưa đổi.

## [1.3.1419] - 2026-12-24

### fix: nhãn tag của truyện hiện đủ chữ ở danh sách

- Anh Bửu: "cách hiển thị của app hiện tại chưa hợp lý, vùng quá ít, thậm chí hiển thị ko đủ 2 chữ". Bìa của hàng danh sách rộng 32–80pt (mặc định 50pt), nhãn `tag` nằm trong bìa nên "Hoàn Thành" cũng bị cắt.
- Hàng danh sách (Khám phá, Thể loại, khối `list` / `ranking` của `explore`, tìm trong một nguồn) và Gợi ý: nhãn chuyển từ bìa sang cột chữ (`ItemTagText`), chữ vàng đứng đầu mô tả ("Hoàn Thành · mô tả…"), hàng không cao thêm; Gợi ý không có mô tả nên nhãn nằm dưới tên. Anh Bửu chọn kiểu C trong mockup https://claude.ai/artifact/JKvjdmmFZ86N79exgPWDkG.
- Lưới, thẻ, banner, tìm mọi nguồn: nhãn vẫn trên bìa, dài thì xuống dòng thứ hai rồi mới cắt. Bản Android chưa đổi.
- Nhãn ở Gợi ý và tìm trong một nguồn (kiểu Danh sách) nay được dịch như tên truyện, trước hiện chữ gốc.

## [1.3.1418] - 2026-12-23

### perf: DongLao bớt CPU phần sinh giọng, không nạp lại mẫu giọng ở mỗi đoạn

- Anh Bửu: "anh muốn giảm cpu và nhiệt khi dùng donglaotts". Decoder đã chạy Core ML từ 1.3.1384; phần còn lại trên ggml là LM + flow head. Đo từng op thấy ba chỗ phí: mỗi đoạn chữ (≤180 ký tự) chạy lại mẫu giọng 41–62 khung qua cả LM; GELU gọi `erff` từng số một (~20% thời gian LM trên ARM); phép nhân ma trận q8 chưa dùng bố cục dotprod.
- Bản vá `Scripts/ci/donglao_patches/dtts-lm-energy.patch`: giữ mẫu giọng trong KV cache (đổi giọng mới tính lại), chép trọng số q8 của LM sang `CPU_REPACK` của ggml (thêm ~28 MB RAM), GELU bằng NEON. Số luồng, QoS, model, tốc độ đọc giữ nguyên.
- Đo trên runner CI Apple M1 ảo, 4 câu, 3 vòng xen kẽ, cùng cờ build iOS: CPU phần LM 3,4–4,8 → 1,8–2,3 ms mỗi khung 80 ms (trung vị 3,8 → 2,2, giảm ~40%). Chỉ là phần LM, chưa gồm decoder Core ML; chưa đo CPU / nhiệt trên iPhone.
- Tiếng: không trùng từng bit với bản trước (kích hoạt q8 đổi nấc làm tròn), nhưng độ lệch so model f16 ngang nhau (10 giọng × 4 câu, chênh trung bình ~0,25 dB) và độ dài câu như cũ (lệch tối đa 2 khung). Đổi giọng qua lại trên một engine ra đúng từng bit như engine mới.
- Log `[DongLao] Chunk` thêm `prefill_ms` để so trên máy. Chưa nghe thử trên iPhone.

## [1.3.1417] - 2026-12-23

### docs: cho Claude trên máy cloud tự cài codegraph và tự init

- `AGENTS.md` + skill `codegraph-setup`: máy cloud của Claude Code (`CLAUDE_CODE_REMOTE=true`) thiếu `codegraph` hoặc `.codegraph/` thì agent tự cài bản ghim 1.6.7 và chạy `codegraph init` (~20 giây), telemetry tắt. Trên máy của người dùng vẫn là người dùng chạy `init`. Không đổi code app.

## [1.3.1416] - 2026-12-23

### docs: giảm tài liệu AI phải đọc trước mỗi lần sửa code

- `rules.md` chỉ còn phần chung + mục lục; quy chuẩn từng phân hệ chuyển **nguyên văn** sang 12 file `Docs/CodeGraph/rules/*.md`, chỉ đọc mục khớp phần sắp sửa. Phần nói về `validate_links.py` / manifest (đã gỡ từ 1.3.477) dời sang `rules/retired.md`. Không xoá quy tắc nào.
- `.agents/AGENTS.md` gộp vào `AGENTS.md`, chỉ còn bảng trỏ. `.claude/rules/*` thêm dòng trỏ sang file quy chuẩn tương ứng, thêm `reader-ai.md` và `legado.md`.
- CHANGELOG không còn là tài liệu phải đọc; giới hạn hạ từ ~30 xuống 15 entry (vượt thì giữ 10), dời bằng `Scripts/archive_changelog.py` để không phải mở file archive.

## [1.3.1415] - 2026-12-23

### docs: viết lại skill extension_helper theo source engine tiện ích

- Anh Bửu: "extension-helper chưa chắc đúng đâu nhé, em đọc kỹ lại source rồi điều chỉnh skill lại cho hợp lý". Đối chiếu `ExtensionManager*`, `JSExecutor*`, các `*Bootstrap`, `JSDom`, `VideoSourceResolver` và tiện ích thật ở hai kho, sửa các chỗ skill cũ ghi sai: mẫu `chap.js` trả `.text()` làm mất xuống dòng (đổi sang `.html()`); lỗi trả `null` / `[]` giấu nguyên nhân (đổi sang `Response.error`); `detail.detail` là thông tin thêm chứ không phải URL; `genre` trỏ đường dẫn vào `search.js`; `regexp` ép `^https…$`; log xem bằng Xcode.
- Thêm phần thiếu: trang kế ở tham số thứ hai của `Response.success`, từ khoá chưa mã hoá URL, `config`, `load()`, loại audio / forum / news / tts / translate / name, explore, API `Html` / `fetch` / trình duyệt ẩn, bảng log + triệu chứng, chỗ bản Android còn lệch, danh sách soát trước khi giao.
- Hai bản `.agents/skills/` và `.claude/skills/` giống hệt nhau; `extensions-js.md` ghi luật sửa cả hai. Không đổi code app. Chưa viết thử tiện ích mới nào theo skill này trên máy.

## [1.3.1414] - 2026-12-23

### chore: thêm skill extension_helper vào .claude/skills

- Chép nguyên văn `.agents/skills/extension_helper/SKILL.md` sang `.claude/skills/extension_helper/` để Claude Code tự nạp skill viết / sửa tiện ích JavaScript (trước đó chỉ có ở thư mục `.agents/`). Bản trong `.agents/` giữ nguyên; sửa mẫu tiện ích thì sửa cả hai bản. Không đổi code app.

## [1.3.1413] - 2026-12-23

### fix: chuyển truyện mất nguồn chỉ báo thành công khi truyện đã ở nguồn mới, có danh sách kết quả ở hub

- Lỗi (anh Bửu: báo "thành công" mà truyện vẫn ở nguồn cũ, toast chung không biết truyện nào được, truyện nào lỗi). Đọc code thấy bốn chỗ sai, chưa có log để biết anh gặp chỗ nào: truyện bị giữ bản cũ vì chép chương lỗi vẫn đếm là "đã chuyển" (và báo lại ở mỗi lần mở app); chế độ Tự chuyển giấu hẳn truyện lỗi; báo xong trước khi xoá bản cũ; phiên nghe TTS còn giữ tiện ích cũ nên mở từ đĩa nghe vẫn ra nguồn cũ.
- Sau mỗi truyện, app đọc lại kho dữ liệu: đúng tiện ích mới, và bản cũ đã xoá (khi đi luồng Đổi nguồn) thì mới tính là đã chuyển (`MissingSourceRebindCoordinator+Verify`). Ghi lỗi khi gắn tại chỗ ⇒ trả giá trị cũ, Kệ không hiện nguồn mới giả.
- Sheet hub › "Cần xem" có ô kết quả ("2 truyện chưa chuyển được nguồn · Đã chuyển 5 truyện · Xem từng truyện"), chạm ô hoặc chạm toast mở trang "Kết quả chuyển nguồn": từng truyện, truyện lỗi đứng trước kèm lý do; danh sách còn nguyên sau khi mở lại app, × để xoá. Có lỗi mới ⇒ nút hub nháy tới khi xem. Tự chuyển gặp lại cùng một lỗi của cùng truyện ở lần mở app sau thì không toast lại.
- Chương đã tải mà file hỏng / mất không còn giữ truyện cũ lại (giữ cũng không đọc được), chương đó tải lại ở nguồn mới; chỉ lỗi lúc ghi mới giữ truyện cũ. Áp cho cả nút Đổi nguồn thường, toast ghi thêm số chương hỏng.
- Đang nghe truyện vừa được gắn lại nguồn tại chỗ ⇒ phiên nghe nhận tiện ích mới, không ngắt tiếng (`TTSManager.adoptReboundSource`).
- Chưa build trên macOS — chờ CI; chưa thử trên máy.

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

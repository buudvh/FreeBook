# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1211] - 2026-12-02

### feat: từ điển phiên âm riêng cho Siri / Google / từng TTS tiện ích, popup lưu phiên âm chọn nhiều, NghiTTS / VieNeu khớp giữ dấu, gỡ TTS tiện ích xoá sạch dữ liệu của nó

- Anh Bửu 2026-12-02: "thêm từ điển phiên âm cho riêng mỗi tts (kiểu giống vieneutts, vtts, nghitts), các ext tts nếu bị gỡ đi thì hãy [xoá] tất cả dữ liệu lưu quan đến nó (bao gồm config, từ điển phiên âm,...)", "popup lưu phiên âm, cho chọn nhiều option"; duyệt bản diễn đạt, chọn khớp "mọi từ, giữ dấu", "Đổi cả ba sang giữ dấu", ô tích sẵn "Trình đọc đang dùng".
- **Từ điển phiên âm riêng của Siri, Google và mỗi TTS tiện ích** (`TTSToolPhoneticDictionary`, file `FreeBook/TTS/phien-am-trinh-doc.plist` theo trình đọc): khớp cả từ, giữ dấu (như vtts), áp ở tầng service trước "Phiên âm tiếng Nhật" — mục người dùng đi nguyên văn. Cài đặt TTS › "Quản lý riêng của trình đọc" có hai hàng mới khi trình đọc là Siri / Google / tiện ích: "Từ điển phiên âm ›" (màn `TTSToolPhoneticDictionaryView`: tìm, thêm, sửa, xoá, nhập 3 cách, xuất .plist / .json, xoá tất cả) và công tắc "Áp dụng từ điển phiên âm" (mặc định bật). Có trong Sao lưu / Khôi phục (gộp theo trình đọc).
- **Popup "Lưu từ phiên âm" chọn nhiều**: ô vuông cho NghiTTS, VieNeu-TTS, vtts, Siri, Google và từng TTS tiện ích đã cài; "Chọn hết / Bỏ chọn hết"; bỏ mục "Tất cả"; không tích gì ⇒ nút Lưu mờ; quá 6 hàng thì cuộn trong thẻ. Ô tích sẵn = từ điển của màn đang mở, mở từ Reader ⇒ trình đọc đang chọn ở Cài đặt TTS (trước luôn NghiTTS). Toast ghi đúng các từ điển đã ghi được. `PhoneticDictionaryWriter` nhận tập đích (`Target`) thay enum `Destination`.
- **NghiTTS và VieNeu khớp giữ dấu tiếng Việt** (`PhoneticDictionaryKey`: NFC, chỉ gấp `ā ī ū ē ō`, chữ thường — lưu và tra cùng một hàm): mục "ban" không còn đọc thay "bàn" / "bán"; mục NghiTTS có dấu ("mangekyō") nay khớp (trước lưu có dấu mà tra bằng khoá gấp dấu nên không bao giờ khớp). Mục VieNeu cũ đã bị gấp dấu lúc lưu ("hà" thành "ha") chỉ còn khớp chữ không dấu — không chuyển đổi được.
- **Gỡ TTS tiện ích xoá sạch**: ngoài thư mục, cấu hình, ghim, `localStorage` như cũ, nay xoá cả giọng, tốc độ, cao độ, độ dài đoạn, tải trước, công tắc "Phiên âm tiếng Nhật", công tắc + từ điển phiên âm riêng (`TTSToolDataCleaner`, gọi trong `ExtensionTransactionCoordinator.uninstallExtension` — mọi lối gỡ). Câu xác nhận gỡ ghi rõ.
- Tài liệu: `tts.md` (đoạn mới "Từ điển phiên âm — mỗi trình đọc một bộ, khớp giữ dấu"), `ui-conventions.md` (popup chọn nhiều).
- Chưa build (máy Windows), chưa thử trên máy. Chip gợi ý ở màn Thêm từ vẫn chỉ tra ba từ điển offline. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1210] - 2026-12-02

### feat: màn Thêm / Sửa phiên âm, Thêm thay thế TTS, Thêm / Sửa rule dịch, panel Xoá từ rác và Copy gốc theo khuôn thẻ panel Dịch — Lưu mở popup chọn nơi lưu; nút Lưu cỡ thường canh mép trên

- Anh Bửu 2026-12-02 duyệt mockup https://claude.ai/artifact/BbQo8UaMetKkmf6Thyb3o2 ("Thêm vẽ lại màn edit", "mình vẫn muốn kiểu bấm lưu sẽ hiện option lưu hơn", "hiển thị kiểu popup như nhập file đi", "Duyệt, code đi") và https://claude.ai/artifact/VpsBse6b3q14qwLQRozuDo cho Xoá từ rác + Copy gốc ("duyệt"); rồi "nút lưu ở màn dịch nhỏ quá, cứ để to như thường, chỉ cần phần cạnh trên bằng với NE/VP R/C được rồi — sửa đồng bộ cho các sheet khác".
- **Popup chọn nơi lưu** `SaveChoicePopup` + `.saveChoicePopup(…)` (`Views/Common/SaveChoicePopup/`, mới): cùng cơ chế popup nhập file — giữa màn, radio + mô tả, nút "Lưu", chạm ngoài là huỷ, `onConfirm` chạy sau khi popup đóng hẳn; lựa chọn không dùng được thì mờ.
- **Mảnh dùng chung** (`Views/Common/DefinitionPanel/`): `DefinitionTextCard` (ô 2 dòng, dán / xoá luôn có mặt), `DefinitionStatusLine` (dòng trạng thái giữ chỗ), `DefinitionFooterBar` (hàng cuối + nút đặc), `DefinitionCopyButton` (⧉ ở header, panel Dịch dùng lại), `SelectionSentenceCard` (thẻ câu gốc + token của hai panel bôi đen).
- **Nút Lưu / Cập nhật cỡ thường, canh mép trên** (panel Dịch Reader + truyện tranh, màn Sửa từ, mọi màn mới ở dưới): cao 44 ôm chữ, mép trên bằng mép trên cụm NE|VP|PN · R|C, phần dư thò xuống — thay nút gọn 32 của 1.3.1207 (`AppFilledButtonStyle.isCompact` bỏ).
- **Thêm từ phiên âm** (`AddWordSheet`): thẻ "Từ gốc", thẻ phiên âm 2 dòng, hàng "Gợi ý" cao cố định, dòng trạng thái (lỗi khoá đỏ / nhắc / "Đọc X thành …"), ⧉ chép từ gốc; "Lưu" ở hàng cuối ⇒ popup NghiTTS / VieNeu-TTS / vtts / Tất cả, chọn sẵn từ điển của màn gọi (thay `Menu` 4 mục ở header). Chip gợi ý + nhấn giữ xoá tách sang `AddWordSheet+Suggestions` (file chính vượt 400 dòng).
- **Sửa từ phiên âm** (`EditWordSheet`): cùng khung, thẻ "Từ gốc" chỉ đọc, "Lưu" ở hàng cuối lưu thẳng (một nơi lưu). `TTSReplacementSuggestionSection` có kiểu `.labeledRow` thay `.singleRow`.
- **Thêm thay thế TTS** (Reader, `AddTTSReplacementSheet`): bỏ `Form` 4 section ⇒ thẻ "Gốc" (viền đỏ khi mẫu sai), thẻ "Đọc thành" 2 dòng + công tắc "Kích hoạt thay thế", hàng "Gợi ý", dòng trạng thái (lỗi / cảnh báo đầu tiên của `TTSReplacementRuleValidator`, hết lỗi thì tóm tắt); "Lưu" ⇒ popup Riêng truyện này / Chung. Nay là **sheet đo trước** (`.glassPremeasuredSheet`, trước `.fittedSheet` 500).
- **Thêm / Sửa rule dịch** (`QuickTranslationRuleEditorSheet`, vẫn toàn màn): `Form` ⇒ `ScrollView` các thẻ (`+Cards`): thẻ "Mẫu" (dòng / bộ khi sửa, dán / xoá, ô nhập, dải chip token, bảng token, **ô giữ chỗ cao cố định** cho thanh min–max của token đang chọn — chạm token không đẩy thẻ dưới), thẻ "Dịch" (ô nhập, hàng "Chèn" `{i}`, aa…AA), thẻ Kiểm tra **2 dòng cố định** (lỗi lưu > lỗi cú pháp > cảnh báo, thừa "+N"); header ⧉ chép mẫu + 📖 Hướng dẫn. "Lưu" ⇒ popup ba bộ (riêng truyện / tên chương / chung — thêm không có truyện thì "riêng" mờ; trước đó chạm Lưu lưu thẳng), sửa mà đổi mẫu ⇒ popup Thay rule cũ / Lưu thêm rule mới, sửa không đổi mẫu ⇒ lưu thẳng. Bảng token **giữ xuống dòng** (mockup vẽ một hàng cho gọn; 1.3.339 bỏ cuộn ngang vì token bị khuất). `QuickTranslationRuleDraftIssuesView` bỏ.
- **Panel Xoá từ rác**: header + ⧉, thẻ câu gốc + token như Dịch (chữ khớp mẫu **gạch đỏ** ngay trong câu), thẻ "Mẫu xoá" (dán / xoá + hàng "Còn lại" = câu sau khi xoá + "N chỗ khớp"), dòng trạng thái, nút "Xoá" đỏ; bỏ phụ đề và nút "Huỷ" (vuốt xuống / chạm ngoài là đóng).
- **Panel Copy gốc**: thẻ câu gốc + token, thẻ xem trước (chữ sẽ copy 2 dòng chữ to + hàng "Dịch" của cụm + số ký tự), dòng nhắc "Vuốt xuống / chạm ra ngoài cũng copy đúng cụm này", nút "Copy"; mọi đường đóng vẫn copy như cũ. Hai panel bỏ lề ngang riêng (nơi trình bày đã đệm 16 — trước cộng đôi).
- Tài liệu: `ui-conventions.md` (mục mới "Màn thêm / sửa khác theo khuôn panel Dịch", panel Dịch), `tts.md`, `translation.md`.
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1209] - 2026-12-02

### perf: mọi sheet không mở toàn màn theo luật nhớ chiều cao — lần đầu cao cố định tính theo phần tử, lần sau mở đúng chiều cao đã đo

- Anh Bửu 2026-12-02: "sửa luôn tất cả sheet chưa sửa theo kiểu cố định lần đầu mở và đo chiều cao lưu lại, lần sau mở thẳng theo chiều cao", chọn "Em tính theo phần tử" cho lần đầu, rồi "Phần chiều cao chỉ làm các sheet không hiển thị full màn hình thôi nhé".
- Bỏ `.presentationDetents` nấc cứng, gắn `.fittedSheet(<tên>, fallbackHeight: <cộng phần tử>)` (phép cộng ghi ở comment từng chỗ) cho: Hẹn giờ tắt phim / nhạc (0,64 ⇒ 535), Dịch phụ đề / Dịch lời (nửa ⇒ 770), Tra từ điển trình duyệt (nửa ⇒ 440), Kiểu hiển thị danh sách (nửa ⇒ 450; bản gọn 268 ⇒ 218 / 250, đo `.content`), Bản cập nhật mới (490), Có gì mới (344), Nhập kho tiện ích (235), Chọn script của tiện ích (650), Thêm / Sửa công cụ tra cứu (260 ⇒ 235), Thêm / Sửa từ lọc rác (320), Thêm / Sửa quy tắc TOC (340 ⇒ 320), Thử rule (0,6 ⇒ 290), Thêm / Sửa quy tắc thay thế TTS (nửa ⇒ 380), Hẹn giờ · mục lục TTS (0,88 ⇒ 710), Thêm thay thế TTS (nửa ⇒ 500), Cài đặt trình đọc (0,75 ⇒ 610, bật dịch 720 — chuyển từ chỗ mở `ReaderView` vào `ReaderSettingsView`), Cài đặt dịch truyện tranh (nửa ⇒ 390 / 560), Nhập truyện · Chọn cấu trúc (nửa ⇒ 470), Tất cả tập phim (nửa ⇒ theo số hàng / số tập), dòng báo tải nhiều tập (0,2 ⇒ 120). Khoá theo trạng thái lúc mở ở chỗ nội dung khác nhau (bật / tắt dịch, scope, số tập).
- **Giữ như cũ**: sheet mở toàn màn (Cài đặt tiện ích, Cài đặt trình duyệt, Lịch sử trình duyệt, AI, Sửa rule, Thông báo…), bảng chia sẻ / chọn file, trình duyệt / đăng nhập web, trình sửa script / JSON, mục lục Reader / truyện tranh (0,88), bốn panel bôi đen; danh sách dài hơn màn (Chọn bảng mã, Chọn quy tắc TOC, Tất cả tập của phim > 12 hàng / 16 tập) giữ nửa màn — `.fittedSheet` nhớ số đo dài hơn màn thì lần sau toàn màn mãi.
- Ba agent làm song song theo ba nhóm thư mục, phiên chính đọc lại diff. Tài liệu: `ui-conventions.md`.
- Chưa build (máy Windows), chưa thử trên máy. Hẹn giờ · mục lục TTS là `TabView` kiểu trang — đầu dò có thể đo khung trang (số nhớ = chiều cao đang hiện). `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1208] - 2026-12-02

### feat: dòng nghĩa rule của panel Dịch gọn — nghĩa rule đầu dòng, ô phạm vi R / C / T + trạng thái ngắn cuối dòng

- Anh Bửu 2026-12-02: "mockup lại hàng hiện nghĩa của rule cho gọn", chọn **kiểu A** ở mockup https://claude.ai/artifact/82tQJqqezsjdkgkodFJ3mW (so với bản hiện tại, kiểu B nhãn đầu dòng, kiểu C chỉ chữ).
- Thẻ Rule (`ReaderDefinitionOverlayView+Rules`, dùng chung Reader + truyện tranh): dòng dưới chip giờ là chữ rule sinh ra ở đầu dòng (cuộn ngang, bôi chọn được; rule thua ⇒ chữ mờ, rule tắt ⇒ gạch ngang), cuối dòng ô vuông phạm vi **R** riêng (đỏ) · **C** chung (xám) · **T** tên chương (tím) + trạng thái ngắn "áp dụng" (màu nhấn) / "thua #N" (cam) / "tắt" (xám) / "token tắt" / "quá phức tạp". Bỏ chuỗi đầu dòng "dòng 496 · chung · đang áp dụng" — số dòng đã có trên chip "#496". Trợ năng đọc đủ "nghĩa rule, bộ, trạng thái".
- `ReaderRuleChipStyle` thêm `scopeLetter` / `scopeColor` / `shortLabel` / `statusColor`.
- Tài liệu: `ui-conventions.md` (mục "Panel Dịch & màn Sửa từ").
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1207] - 2026-12-02

### fix: nút Lưu / Cập nhật của panel Dịch và màn Sửa từ gọn, cao bằng cụm NE|VP|PN · R|C

- Anh Bửu 2026-12-02: "nút lưu phình quá so với nút ne/vp r/c nhìn khá khó chịu".
- `AppFilledButtonStyle` thêm `isCompact` (mặc định `false` — mọi nút đặc khác giữ nguyên): cao 32, chữ 14pt nửa đậm, lề ngang 12. Hàng cuối của panel Dịch (`ReaderDefinitionOverlayView+Rows`) và màn Sửa từ / Thêm từ (`DictEntryEditSheet+Layout`) dùng `AppFilledButtonStyle(fullWidth: false, cornerRadius: 8, isCompact: true)` (trước cao 44, chữ 17, bo 10); hàng cuối cao 44 ⇒ 36.
- Tài liệu: `ui-conventions.md` (mục "Panel Dịch & màn Sửa từ").
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1206] - 2026-12-02

### fix: panel Dịch bớt lề, badge màn Thêm / Sửa từ không còn thành "…", Quản lý nghĩa từ cao vừa nội dung

- Anh Bửu 2026-12-02 (ảnh máy bản 1.3.1205): "Màn dịch padding lớn quá", "Màn quản lý nghĩa phần dưới dư quá nhiều", "Thêm tiền tố hậu tố có dấu ... gì rất lạ".
- **Panel Dịch** (`ReaderDefinitionOverlayView`): bỏ lề ngang 20 của riêng panel — nơi trình bày (Reader, truyện tranh) đã đệm 16, cộng lại thành 36 mỗi bên; khoảng trên 25 ⇒ 14 (chỉ chừa thanh kéo), bỏ lề dưới 8 thừa.
- **Badge ở header màn Sửa từ / Thêm từ** (`DictEntryEditSheet+Rows`): 1.3.1205 đặt `layoutPriority(-1)` để badge co trước khi chật, nhưng `Spacer` của `GlassSheetTitleBar` (ưu tiên 0) lấy hết chỗ trước ⇒ badge chỉ còn "…" kể cả khi đủ chỗ. Bỏ ưu tiên âm; tiêu đề `GlassSheetTitleBar` ưu tiên 1 để khi thật sự chật thì badge cắt đuôi, tiêu đề giữ đủ.
- **Quản lý nghĩa từ** (`ManageDefinitionsView`): `.fittedSheet("Quản lý nghĩa từ", fallbackHeight: 480)` — trước mở toàn màn, dư mảng lớn dưới thẻ. Lần đầu 480 (tiêu đề 56 · chữ + Hán Việt 34 · 5 nhóm × 56 · dòng trạng thái 18 · khoảng cách 28 · lề 28 · vạch home 34), từ lần sau số đã đo; kéo lên toàn màn được.
- Tài liệu: `ui-conventions.md`.
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1205] - 2026-12-02

### feat: panel Dịch và màn Sửa từ / Thêm từ bố cục thẻ cao cố định — Tra ở góc trên, nút chép chữ gốc, chip rule "#dòng", Lưu cùng hàng nơi lưu

- Anh Bửu 2026-12-02: "thiết kế lại màn hình dịch của reader cho gọn gàng và đẹp hơn", "cần cố định đủ thành phần … ô nhập nghĩa cần có 2 hàng", "cần sửa các màn edit khác học theo màn dịch này", "Tôi muốn thêm 1 nút copy từ gốc đã chọn", "hiển thị dòng thứ mấy của mỗi chip rule trên dịch gọn hơn" (chọn "#12 nhỏ"); duyệt mockup https://claude.ai/artifact/UfYyo4ohGyp4dYYSQxNewb.
- **Panel Dịch** (`ReaderDefinitionOverlayView` + `+Rows` + `+Rules`, dùng chung Reader + truyện tranh) — 6 khối cao cố định: header "Dịch" + ⧉ chép chữ gốc đang chọn + "🔍 Tra ⌄" (menu công cụ tra cứu + "Sửa danh sách", thay dải nút tra cứu cuối panel) · thẻ câu gốc (viên ‹ › hai đầu) + token · thẻ ô nghĩa 2 dòng (dán / xoá luôn có mặt, vòng xoay thay nút xoá khi đang tra) + aa…AA và ⚙ Quản lý nghĩa · hàng "Nghĩa" + chip · thẻ Rule (chip một dòng `#dòng mẫu` + "+ Rule"; dòng nghĩa rule "dòng N · bộ · trạng thái" + chữ rule) · hàng cuối NE|VP|PN, R|C, nút **Lưu** ôm chữ (trước là nút "Cập nhật" rộng một hàng). Chip đang chọn / nút loại đang chọn theo màu nhấn.
- **Màn Sửa từ / Thêm từ** (`DictEntryEditSheet`, `+Layout` mới, `+Rows`) cùng khung: Tra + ⧉ ở header cạnh badge và bút chì (badge co trước khi hàng chật); bút chì gõ lại chữ gốc **ngay tại hàng chữ gốc** (Return ⇒ về hàng chữ) thay vì chèn ô; thẻ ô nghĩa + aa…AA (+ Nhật | Anh ở chế độ từ điển, ⚙); hàng chip "Nghĩa"; **dòng trạng thái giữ chỗ** — một câu, lỗi đỏ > cảnh báo ghi đè cam > thông tin xám (trước mỗi câu một dòng chèn thêm); hàng cuối R | C của danh sách (trước ở cuối hàng aa…AA) + nút "Cập nhật" / "Thêm".
- Mảnh dùng chung mới ở `Views/Common/DefinitionPanel/`: `DefinitionHeaderActions` (⧉ qua `ClipboardCopier`, toast "Đã chép …"; menu Tra), `SelectionChevronPill`, `.definitionCard()`, `.definitionRowLabel()`. `ReaderRuleTraceChip` gọn một dòng (phạm vi + trạng thái đọc ở dòng nghĩa rule).
- Không đổi luật lưu / tra / rule. Tài liệu: `ui-conventions.md` (mục mới "Panel Dịch & màn Sửa từ — bố cục thẻ", sửa mục "Danh sách vế trái chữ Hán").
- Chưa build (máy Windows), chưa thử trên máy — nhất là chiều cao thật của các khối, menu Tra trong sheet, chỗ badge dài ở header Sửa từ trên máy 375 pt. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1204] - 2026-12-02

### fix: header màn duyệt Lọc name local không còn trong suốt sau khi đóng sheet con của màn Sửa từ; log chuỗi màn khi sheet chồng sheet

- Anh Bửu 2026-12-02: "mở quản lý tiền tố hậu tố rồi đóng đi thì header duyệt tên riêng bị trong suốt dẫn đến title và icon bị đè lên header của reader" — bị ngay lúc đóng màn Quản lý (màn Sửa từ còn mở), cả với màn Thêm / Sửa của hàng Tiền / Hậu; duyệt bản diễn giải, gửi log phiên 1.3.1202 (đúng chuỗi Sửa từ ⇒ Quản lý ⇒ đóng, không dòng lỗi — đầu dò header chỉ ghi lúc màn hiện ra nên không bắt được lúc hỏng).
- **`LocalNameFilterSheet`** (màn toàn màn chứa màn duyệt) tự vẽ nền đặc `systemBackground` phủ cả vùng an toàn: sheet chồng sheet trên màn này để lộ Reader phía sau qua vùng header (thanh điều hướng iOS 26 không có nền) — có nền đặc thì không gì lộ ra. Nguyên nhân phía UIKit **chưa xác nhận**.
- **Log chẩn đoán `🧭 [PresentChain]`** (`PresentationChainProbe`, file mới ở `Views/Common/FittedSheet/`): sheet đo trước mở từ màn đã được trình bày ⇒ ghi chuỗi màn từ gốc cửa sổ lúc mở xong, đóng xong / vuốt đóng (và lại sau 0,4 s): tên type · kiểu trình bày · có trong cửa sổ không · khung thật trong cửa sổ · độ mờ nền / alpha. Chỉ khi bật Ghi log.
- Tài liệu: `ui-conventions.md` (mục "Màn toàn màn thay sheet").
- Chưa build (máy Windows), chưa thử trên máy. Còn bị thì xin anh log phiên có bật Ghi log (dòng `🧭`). `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1203] - 2026-12-02

### fix: Thêm / Sửa từ màn Quản lý tiền tố, hậu tố phủ lên — màn Quản lý đứng yên, không đóng rồi chạy lên lại

- Anh Bửu 2026-12-02: "mở thêm tiền tố hậu tố từ quản lý tiền tố hậu tố rồi đóng sẽ có hiệu ứng quản lý tiền tố hậu tố chạy lên lại khá khó chịu. Hãy làm nó đứng nguyên đó, chỉ là bị che bởi sheet mới như sửa từ ấy, chứ đừng đóng lại … Nhớ rule thiết kế này"; duyệt bản diễn giải.
- **Màn Quản lý tiền tố, hậu tố** (`LocalNameFilterAffixManagerView`) tự trình bày màn Thêm / Sửa (`LocalNameFilterAffixManagerEditor`) bằng `.glassPremeasuredSheet` ở gốc màn — sheet đo trước, UIKit trình bày **chồng** lên, màn Quản lý đứng yên phía dưới; đóng màn Thêm / Sửa (lưu hay vuốt) ⇒ màn Quản lý đọc lại danh sách. Bỏ chuỗi 1.3.1176 (đóng màn Quản lý ⇒ mở Thêm / Sửa ở lớp hai ⇒ đóng thì mở lại màn Quản lý): `LocalNameFilterReviewAffixRows` chỉ còn mở / đóng màn Quản lý (bỏ `pendingEdit`, `managerEdit`, `.sheet` thứ hai, tham số `onEdit`). Lỗi "hiện rồi tự đóng" mà chuỗi cũ né là của `.sheet` SwiftUI lồng; sheet đo trước là `UIHostingController` riêng nên không dính.
- **Hai luật thiết kế** ghi vào `ui-conventions.md` (mục mới "Luật thiết kế màn / sheet" + đoạn "Sheet con phủ lên, sheet cha đứng yên" thay luật "Không trình bày sheet lớp ba"): (1) mọi thành phần luôn có mặt, chiều cao cố định — không xổ ra / chèn thêm; (2) không đóng sheet cha để mở sheet con. Sửa ghi chú màn Quản lý ở `translation.md`, comment `DictEntryEditChildSheet`.
- Chưa build (máy Windows), chưa thử trên máy — nhất là chồng ba lớp (Sửa từ ⇒ Quản lý ⇒ Thêm / Sửa) với bàn phím. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1202] - 2026-12-02

### perf: chiều cao lần đầu tính riêng cho từng sheet (Dịch QT 400, Bộ lọc 320, Thứ tự rule 230); panel bôi đen về như cũ — khớp theo nội dung

- Anh Bửu 2026-12-02: "nên tính toán kỹ 'Khoảng vừa' cho từng màn sheet, dùng giữa màn hình là quá ẩu", "ý tôi là claude tự tính xem với chừng đó phần tử trong sheet thì cho con số cố định ban đầu mỗi sheet bao nhiêu", rồi "panel Dịch, Copy gốc … đang đặt rất ổn rồi (bản cũ)"; duyệt bản chốt.
- **Chiều cao lần đầu cố định, tính theo phần tử** (`.fittedSheet(_:fallbackHeight:)` — mới; luật 1.3.1201 giữ: từ lần sau số đã nhớ, không đổi nấc khi đang mở): Dịch QT trình duyệt **400** (tiêu đề 56 · "Bản gốc" 2 dòng 91 · "Bản dịch" 3 dòng 131 · hàng nút 36 · khoảng cách 28 · lề dưới 24 · vạch home 34); Bộ lọc tiện ích **320** cho lần đầu của mỗi tab (tiêu đề 56 · khung nhóm 35 · ~3 mục lọc × 60 · vạch home 34); Thứ tự ưu tiên rule **230** khi mở lúc truyện chưa "Đặt riêng" (tiêu đề 56 · nhóm 40 · hàng công tắc 44 · vạch home 34), đã đặt riêng ⇒ toàn màn (danh sách tiêu chí dài) — nhớ riêng theo hai trạng thái.
- **Panel Dịch / Xoá từ rác / Copy gốc của Reader + panel Dịch truyện tranh về đúng như trước 1.3.1201**: `FittedSheetSizer` có thêm **chế độ theo nội dung** (`followsContent`, luật cũ giữ nguyên văn — mở ở số đã nhớ, mở xong khớp theo nội dung cả hai chiều, co giãn mượt, giữ nấc lúc bàn phím / sheet con rồi áp sau); chỉ 4 panel này dùng.
- Tài liệu: `ui-conventions.md` (mục "Sheet cao vừa nội dung").
- Chưa build (máy Windows), chưa thử trên máy. Máy đã mở các sheet này trước đây ⇒ đã có số nhớ, con số mới chỉ thấy ở lần đầu trên máy mới / tab Bộ lọc chưa mở bao giờ. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1201] - 2026-12-02

### perf: sheet cao vừa nội dung không bao giờ đổi chiều cao khi đang mở — lần đầu nấc cố định, đo rồi nhớ cho lần sau

- Anh Bửu 2026-12-02: "lần đầu hiển thị sheet hãy để nó hiển thị cố định một khoảng vừa, sau đó đo và lưu lại chiều cao cần thiết (tuyệt đối không điều chỉnh chiều cao lần đầu để khỏi giật), lần thứ 2 trở đi thì dùng chiều cao đã lưu"; duyệt bản diễn đạt, chọn "giữ nguyên cao" cả khi nội dung đổi do thao tác lúc đang mở, và **bỏ đợt 4** (đo trước panel bôi đen).
- **Luật mới của `FittedSheetSizer`** (bộ `.fittedSheet` chung): nấc lúc mở = chiều cao đã nhớ của sheet (`SheetHeightMemory`, qua các lần mở app); chưa nhớ ⇒ nấc cố định (`fallbackDetent` — thường nửa màn; Thứ tự ưu tiên rule toàn màn). Số đo sau khi trình bày xong **chỉ ghi nhớ cho lần mở sau** (log `📐 [FitSheet] <tên>: Nhớ cho lần mở sau: A ⇒ B (đang hiện C, giữ nguyên)`), **không** đổi nấc đang hiện — kể cả lần đầu, kể cả khi nội dung đổi; số đo lúc bàn phím hiện không ghi. Người dùng vẫn tự kéo lên toàn màn được. Bỏ luật cũ "theo nội dung cả hai chiều, co giãn mượt sau khi mở" (1.3.1169–1191) và bước "giữ nấc chờ sheet con đóng rồi áp".
- Áp cho các sheet còn dùng `.fittedSheet`: 4 panel bôi đen (Dịch / Xoá từ rác / Copy gốc của Reader, Dịch truyện tranh), Dịch QT của trình duyệt, Bộ lọc tiện ích (nhớ theo từng tab), Thứ tự ưu tiên rule, và đường lùi `.sheet` của các sheet đo trước. Sheet **đo trước** (hub, đĩa nghe, "+", Tuỳ chọn truyện, Sửa từ, playlist, bộ sưu tập, các sheet có ô nhập…) giữ nguyên — đã đúng chiều cao ngay lần đầu.
- Tài liệu: `ui-conventions.md` (mục "Sheet cao vừa nội dung": luật mới, đợt 4 bỏ).
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1200] - 2026-12-02

### perf: màn Sửa từ / Thêm từ đo nội dung trước khi mở ở mọi chỗ — trượt lên đúng chiều cao ngay lần đầu

- Anh Bửu 2026-12-02: "tiếp tục đợt 3, làm màn Sửa từ" (đợt 3 của kế hoạch 4 đợt; anh đã gạt cách "tra xong rồi mới mở" — "làm vậy chậm lắm").
- **Khảo sát**: các hàng nạp sau khi mở của `DictEntryEditSheet` (dải token, ô nghĩa, dải chip nghĩa) **vốn đã cao cố định** (32 / 52–56 / 36) ⇒ không cần thêm hàng giữ chỗ. Màn vẫn co / giãn lúc mở vì `FittedSheetSizer` nhớ **một** chiều cao cho cả một kiểu màn (`Sửa từ|list|…|new/source/edit`) trong khi hàng phụ (lọc name), phần riêng của từng danh sách, dòng báo khác nhau theo màn.
- **Màn Sửa từ** (`DictEntryEditSheet`): bỏ `NavigationStack` (chiếm hết khung, không đo trước được) — tiêu đề "Sửa từ" / "Thêm từ" + badge + bút chì ở `GlassSheetTitleBar`; bỏ hai bộ đo chiều cao (`GeometryReader` + `PreferenceKey`) và nấc vừa khít riêng; `+FittedDetent` chỉ còn `PresentationChrome`: sheet đo trước ⇒ gắn đầu dò (`FittedSheetOpeningProbe` — bộ giữ focus ô nghĩa vẫn biết sheet con phủ lên / sheet đang đóng / mở xong để focus ô chữ gốc của màn Thêm), đường `.sheet` cũ ⇒ nửa màn + lớn. Đóng sau khi lưu: `premeasuredSheetActions.close(fallback: dismiss)` (mới — gọn cho view mở được cả hai đường).
- **Mọi chỗ mở** đổi sang `.glassPremeasuredSheet`: danh sách VP / Name riêng + chung (`DictionaryListView`, `GlobalBaseDictionaryListView` — cả "Thêm từ mới" nhiều dòng của `DictEntrySheet`, nay `VStack` + ô nhập cao 180), Pronouns / Phiên âm (`BaseDictionaryListView` — "Sửa mục"), màn duyệt tên riêng AI / Lọc name local (`ReaderAINameReviewSheet`), Hậu tố / Tiền tố, Không phải name, Bộ chữ của luật, token tùy chọn, Danh sách họ. Sheet con của màn Sửa từ (`DictEntryEditChildSheet.Host` — Thêm / Sửa tiền tố, hậu tố từ hàng Tiền / Hậu, màn Quản lý tiền tố, hậu tố) cũng là sheet đo trước; màn Quản lý (`LocalNameFilterAffixManagerView`) bỏ `NavigationStack` ⇒ `VStack` + `GlassSheetTitleBar`. Vỏ bọc đóng sheet bằng `close(fallback:)`: `LocalNameFilterSuffixEditorSheet` (+ hộp Lưu riêng / chung), `QuickTranslationSurnameEditorSheet`.
- Tài liệu: `ui-conventions.md` (mục "Sheet cao vừa nội dung"), `translation.md` (đoạn nấc của màn Sửa từ).
- Chưa build (máy Windows), chưa thử trên máy — kiểm: log `📐 [PreSheet] Sửa từ · …: đo N` thay cho `📐 [FitSheet] Sửa từ|…`; màn Thêm (ô chữ gốc mở sẵn) vẫn tự focus sau khi trượt lên xong; gõ ô nghĩa / AA ở màn Thêm hậu tố không mất chữ, không tắt bàn phím. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1199] - 2026-12-02

### perf: Thêm / Sửa từ TTS, Nhân bản giọng, Nhập phim / truyện tranh, Thông tin phim đo nội dung trước khi mở; Bộ lọc tiện ích nhớ chiều cao theo tab

- Anh Bửu 2026-12-02: "tiếp tục đợt 2, làm phần còn lại", rồi duyệt "làm tiếp, commit riêng" sau bản sửa 1.3.1198.
- **Đo trước** (`.glassPremeasuredSheet`, thân `VStack` các ô — `GlassSheetTitleBar` / `GlassSheetSection` / `.glassSheetCell()`, đóng bằng `premeasuredSheetActions.dismiss()`): `AddWordSheet` (Reader + ba màn từ điển phiên âm NghiTTS / VieNeu / vtts; nút Lưu `Menu` 4 đích ở thanh tiêu đề), `EditWordSheet` (ba màn từ điển), `VieNeuVoiceCloneSheet` (sheet chọn giọng VieNeu; khối tiến trình lúc Lưu hiện thêm ⇒ sheet giãn mượt), `LocalComicImportSheet` / `LocalVideoImportSheet` (Kệ › Nhập từ file; vẫn dọn thư mục tạm ở `onDisappear` khi chưa bấm Nhập), `VideoWatchInfoSheet` (màn xem phim — `.premeasuredSheet` nền đen, giới thiệu dài thì cuộn trong sheet).
- **Chip nạp sau khi mở không làm sheet đổi cao**: hàng "Gợi ý phiên âm" của Thêm từ và hàng "Gợi ý" của Sửa từ luôn hiện, **cao cố định** (đang dựng / "Chưa có gợi ý" / dải chip cuộn ngang) — `TTSReplacementSuggestionSection` thêm kiểu `.singleRow` (mặc định `.section` giữ nguyên cho các sheet thay thế TTS còn dùng `Form`).
- **Bộ lọc tiện ích** (`ExtensionFilterSheet`): mục lọc đọc **sau** khi mở (quét script) nên không đo trước được ⇒ giữ `.fittedSheet` nhưng nhớ chiều cao **theo từng tab** (khoá có `packageId` + tab) thay vì một số chung cho mọi tiện ích ⇒ từ lần mở thứ hai của mỗi tab mở đúng cao.
- Không chuyển (ghi lý do): Dịch QT của trình duyệt (bản dịch tính sau khi mở, sheet dùng chung chỗ trình bày với Tra từ điển), Thứ tự ưu tiên rule (kéo đổi thứ tự cần `List`), "Sửa mục" của từ điển gốc (chung chỗ trình bày với màn Sửa từ Pronouns — đợt 3).
- Tài liệu: `ui-conventions.md` (mục "Sheet cao vừa nội dung"), `tts.md` (chip gợi ý `.singleRow`).
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1198] - 2026-12-02

### fix: Sửa thông tin truyện không còn hiện 2 lần; sheet tuỳ chọn truyện (⋮) đo nội dung trước khi mở — hết giật

- Anh Bửu 2026-12-02 (thử 1.3.1197, log `TangCongCac-log-1400-20261202-1054`): "sửa thông tin truyện hiển thị 2 lần", "context menu truyện bị giật"; duyệt bản diễn đạt + "làm tiếp, commit riêng" các sheet còn lại.
- **Hiện 2 lần — nguyên nhân** (log): bấm ✎ ở sheet tuỳ chọn truyện ⇒ sheet đó đóng, ngay sau đó sheet đo trước "Sửa thông tin truyện" gọi `present` lúc màn kia còn trượt xuống ⇒ UIKit **hoãn** lượt trình bày (không từ chối) nên `presentingViewController` còn `nil`; `PremeasuredSheetAnchor` tưởng bị từ chối, dựng thêm controller mới mỗi 0,1 s (log 11 lần `đo 492` trong 1,3 s rồi `❌ UIKit chưa nhận trình bày — bỏ, hạ cờ`) ⇒ vài bản được UIKit mở muộn, sheet mồ côi (Lưu / vuốt không còn ai giữ).
- **Sửa** (`PremeasuredSheetModifier`, chung mọi sheet đo trước): còn màn nào trong chuỗi trình bày đang mở / đóng (`isBeingPresented` / `isBeingDismissed`) ⇒ **chưa** `present`, chờ (thử lại mỗi 0,1 s, nay tối đa 2 s); đã `present` mà UIKit chưa nhận ⇒ giữ đúng controller đó (`pendingSheet`), lần sau thấy nó đã lên (`presentingViewController` / `isBeingPresented`) thì nhận, không dựng bản thứ hai; bỏ cuộc / nơi trình bày đổi mục / hạ cờ ⇒ bỏ lượt chờ, UIKit đã mở muộn thì đóng luôn (log `❌ [PreSheet] … UIKit mở muộn lượt đã bỏ — đóng`).
- **Giật — sheet tuỳ chọn truyện** (`BookActionSheet`, log `📐 [FitSheet] Tuỳ chọn truyện: … 399 ⇒ 377`): nay là sheet đo trước (`.glassPremeasuredSheet(item:key: "Tuỳ chọn truyện")` ở Kệ, Tìm trên kệ, Bộ sưu tập, kèm `.modelContext` cho hàng bộ sưu tập + "Chuyển sang nguồn") ⇒ trượt lên đúng chiều cao ngay lần đầu dù bìa / số dòng tên / số ô lưới / dải mất nguồn đổi theo truyện. Thân bỏ `ScrollView` riêng + `.fittedSheet`. Thao tác (Sửa thông tin, Đổi nguồn, Tải, Xoá…) phát **sau khi sheet đóng xong**, ngay trước `onDismiss` của chỗ mở (`premeasuredSheetActions.dismissThen` — mới, `PremeasuredSheetController.afterDismiss`) ⇒ sheet / trang kế mở khi không còn gì đang trượt; "Đọc tiếp" xếp hàng reader như cũ (onDismiss mở).
- Tài liệu: `ui-conventions.md` (mục "Sheet cao vừa nội dung").
- Chưa build (máy Windows), chưa thử trên máy — kiểm: bấm ✎ ⇒ một sheet Sửa thông tin, log chỉ một dòng `📐 [PreSheet] Sửa thông tin truyện: đo …`; mở ⋮ ⇒ log `📐 [PreSheet] Tuỳ chọn truyện: đo …`, không còn `📐 [FitSheet] Tuỳ chọn truyện`. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1197] - 2026-12-02

### perf: các sheet có ô nhập (Playlist mới, Ghi chú, Sửa thông tin truyện, token, cặp ngoặc, mục từ điển gốc, nhập nguồn URL) đo nội dung trước khi mở

- Anh Bửu 2026-12-02: "tiếp tục đợt 2, làm các sheet có ô nhập" (sau khi đợt 2 phần đầu 1.3.1196 CI xanh).
- **Sheet đo trước có ô nhập**: nội dung của `.glassPremeasuredSheet` nay **luôn** nằm trong một `ScrollView` (`alwaysScrolls`, mới ở `PremeasuredSheetAnchor` / `PremeasuredSheetController`; thay `scrollsWhenTall` cho sheet kính). Lý do: bàn phím làm khung sheet thấp đi ⇒ `ViewThatFits` của `scrollsWhenTall` đổi nhánh ⇒ nội dung bị dựng lại, ô nhập mất focus. `ScrollView` có chiều cao tự nhiên bằng nội dung nên đo trước vẫn đúng; cao hơn khung thì cuộn, kéo xuống ẩn bàn phím (`scrollDismissesKeyboard(.interactively)`). Sheet đợt 2 phần đầu (Thêm vào playlist, bộ sưu tập) dùng chung đường này.
- **Bảy sheet** đổi `NavigationStack` + `Form` ⇒ `VStack` các ô (`GlassSheetTitleBar` có nút Lưu / Tạo / Nhập, `GlassSheetSection`, `.glassSheetCell()`, lề chung `.glassSheetContentPadding()` — mới), giữ nguyên ô, chữ, thứ tự, focus lúc mở, kiểm lỗi, hỏi bỏ khi vuốt; đóng bằng `close()` (đo trước ⇒ `premeasuredSheetActions.dismiss()`): `PlaylistCreateSheet` (tab Playlist), `ReaderNoteEditorSheet` (Reader + mục Ghi chú của danh sách chương), `BookInfoEditView` (Kệ, Tìm trên kệ, Bộ sưu tập — chỗ mở truyền `.modelContext`), `QuickTranslationCustomTokenEditorSheet` (màn Token tùy chọn, danh sách từ của token, bảng token màn sửa rule), `QuickTranslationRuleBracketEditorSheet` (Bộ ngoặc), `BaseDictionaryEntrySheet` ("Thêm mục" của Phiên âm / Pronouns; "Sửa mục" vẫn `.sheet` vì dùng chung chỗ trình bày với màn Sửa từ của Pronouns ⇒ thân gắn `.premeasuredFallbackFitted`), `LegadoURLImportSheet` (tab Nguồn Legado, việc nhập vẫn chạy ở `onDismiss`).
- **Hỏi bỏ khi vuốt** (`confirmDiscardOnSwipe` / `SheetDismissGuardModifier`): bấm "Bỏ thay đổi" trong sheet đo trước ⇒ đóng qua `premeasuredSheetActions.dismiss()` (trước chỉ gọi `dismiss()` của SwiftUI — không quản lượt trình bày UIKit).
- Chưa làm (đợt 2 còn lại): Thêm từ / Sửa từ của từ điển TTS (`AddWordSheet`, `EditWordSheet` — dải chip gợi ý tải **sau** khi mở, cần giữ chỗ cố định trước), Nhập phim / truyện tranh, Nhân bản giọng, Tuỳ chọn truyện, Bộ lọc tiện ích, Thông tin phim, Thứ tự ưu tiên rule, Dịch QT trình duyệt.
- Tài liệu: `ui-conventions.md` (mục "Sheet cao vừa nội dung").
- Chưa build (máy Windows), chưa thử trên máy — kiểm: gõ trong các sheet trên, bàn phím không tự tắt, chữ không mất; log `📐 [PreSheet] <tên>: đo N`. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1196] - 2026-12-02

### perf: sheet Thêm vào playlist, Chọn / Thêm vào bộ sưu tập đo nội dung trước khi mở — trượt lên đúng chiều cao ngay lần đầu

- Anh Bửu 2026-12-02: "tiếp tục fix giật sheet" — đợt 2 của kế hoạch 4 đợt (anh duyệt 2026-12-01: đổi sheet `Form` sang hàng thường để đo trước được). Làm trước ba sheet chọn danh sách; sheet có ô nhập (Playlist mới, Ghi chú, các màn thêm / sửa một mục) để đợt sau, khi anh thử xong đợt này trên máy.
- **Hạ tầng** (`Views/Common/FittedSheet/`): `.glassPremeasuredSheet(item:key:onDismiss:)` / `(isPresented:key:onDismiss:)` (`GlassPremeasuredSheetChrome`) = `.premeasuredSheet` + nền kính `DrawerGlassSheetBackground` + kiểu kính cho nội dung (nền ô ẩn, `isGlassSheet`, màu nhấn `.appAccentTint()`, tông tối) + `scrollsWhenTall` (danh sách dài hơn màn tự cuộn). `GlassSheetTitleBar` (tiêu đề 22pt đậm trái + nút phải, thay `.pageTitle` + `.toolbar` — sheet đo trước không dùng `NavigationStack`), `GlassSheetSection` (thay `Section`) + `.glassSheetCell()` (ô bo 12 nền mờ như hàng sheet hub). Đóng từ trong sheet: `premeasuredSheetActions.dismiss()` (mới — hạ cờ ở nơi trình bày ⇒ đóng có hiệu ứng rồi `onDismiss`); `PremeasuredSheetController.viewDidDisappear` coi sheet bị đóng bằng đường khác (vd `dismiss` của SwiftUI) như vuốt đóng ⇒ cờ không kẹt "đang mở".
- **`PlaylistAddSheet`, `CollectionPickerSheet`, `CollectionBatchAddSheet`**: bỏ `NavigationStack` + `List` ⇒ `VStack` các ô (cùng nội dung, cùng thứ tự; "Xong" của Chọn bộ sưu tập ở thanh tiêu đề), đóng bằng `close()` (đo trước ⇒ `sheetActions.dismiss()`, đường `.sheet` cũ ⇒ `dismiss()`). Mọi chỗ mở (17) đổi sang `.glassPremeasuredSheet`: màn nghe (`AudioPlayerScreen`, trang Danh sách, nút phụ), màn xem phim (`VideoPlayerScreen`, dải tập, sheet Tất cả tập, thẻ đề xuất), `PlaylistAlbumAddButton`, `PlaylistListItemMenu`, `PlaylistAddBookActionRow`, thanh chọn nhiều của Kệ (`ShelfSelectionActionBar`), Chi tiết truyện, Kệ, Tìm trên kệ, nút kệ trong Reader / mục lục comic (`ShelfToggleFlowModifier`), hàng nút màn xem phim. Sheet đo trước là `UIHostingController` riêng ⇒ chỗ mở sheet bộ sưu tập truyền `.modelContext(modelContext)` cho `@Query`.
- Tài liệu: `ui-conventions.md` (mục "Sheet cao vừa nội dung").
- Chưa build (máy Windows), chưa thử trên máy — kiểm bằng log `📐 [PreSheet] Thêm vào playlist / Chọn bộ sưu tập: đo N` (không còn `📐 [FitSheet]` cho ba sheet này). `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1195] - 2026-12-02

### feat: sheet tuỳ chọn truyện ở Kệ gọn lại — bìa nhỏ, bộ sưu tập thành chip, Đổi nguồn vào lưới; sheet Quản lý tiền tố, hậu tố cao vừa nội dung

- Anh Bửu 2026-12-02: "sheet quản lý tiền tố hậu tố cao quá, dư một mảng lớn ở dưới", "thiết kế lại phần context menu ở kệ sách cho gọn hơn" (duyệt mockup bản gọn, chọn nhãn ô một dòng + "Đổi nguồn" thành ô trong lưới), "mấy icon để phía góc dưới header như cũ".
- **Sheet Quản lý tiền tố, hậu tố** (`LocalNameFilterAffixManagerView`): trước không đặt nấc nên mở gần kín màn ⇒ `.fittedSheet("Quản lý tiền tố, hậu tố")` (cơ chế chuẩn, nhớ chiều cao qua các lần mở app).
- **Sheet tuỳ chọn truyện** (`BookActionSheet`, mở bằng ⋮ ở Kệ / Lịch sử, nhấn giữ ở Bộ sưu tập / Tìm trên kệ): bỏ `List` chia mục (tiêu đề "Truyện" / "Bộ sưu tập" / "Thao tác" + khoảng hở) ⇒ `ScrollView` + `VStack`; bìa 46×64 (trước 86×120), tên 2 dòng, tác giả 1 dòng; ba nút ? · ✎ · 🔖 ở góc dưới phải phần đầu như cũ (lời "?" gộp lời phần đầu + bộ sưu tập). Bộ sưu tập thành một hàng chip cuộn ngang (`BookCollectionChipsRow`, mới — tách khỏi sheet cho file dưới 400 dòng): "📁 Tên ×" (× = bỏ khỏi bộ), cuối hàng "+ Bộ sưu tập" (chọn bộ có sẵn / tạo bộ mới như cũ). "Đổi nguồn" là ô đầu của lưới (trước là dải riêng; dải "Chuyển sang nguồn …" của truyện mất nguồn giữ). Ô lưới thấp hơn (`BookActionTile`: icon 18, nhãn **một dòng** — Trình duyệt, Tải truyện / video / ảnh, Xuất ebook / video / chương, Dịch tên, Gắn / Bỏ NSFW, Bỏ khỏi bộ, Playlist; nhãn đủ ở trợ năng qua `accessibilityTitle`), lưới cách 6.
- Tài liệu: `ui-conventions.md` (mục Kệ Sách / Lịch Sử).
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1194] - 2026-12-02

### fix: màn Thêm / Sửa tiền tố, hậu tố hết mất chữ khi bấm AA và hết tắt bàn phím ở lần chạm đầu — mở từ gốc màn Sửa từ

- Anh Bửu 2026-12-02: "Trong thêm tiền hậu tố, bấm AA thì bị nháy và trở về ban đầu" (chữ ô nghĩa về như cũ, bàn phím đang tắt), "ngoài ra vẫn còn lỗi tự tắt bàn phím khi bấm vào ô nhập lần đầu"; duyệt hướng sửa "dời chỗ mở màn Thêm / Sửa lên gốc sheet Sửa từ".
- **Nguyên nhân** (log máy `TangCongCac-log-1396-20261202-0840`): không phải đo chiều cao — mỗi lần bấm AA / chạm ô nhập, màn Thêm / Sửa hiện **`#tag` mới** của bộ giữ focus kèm "mở sheet" ⇒ SwiftUI **dựng lại** cả màn, mọi `@State` (chữ ô nghĩa, focus) về ban đầu. Màn đó được trình bày từ sâu trong cây view của màn Sửa từ (`accessoryRows` ⇒ `AnyView` ⇒ `VStack` ⇒ `ScrollView` ⇒ hàng Tiền / Hậu). Đây là lỗi của iOS 26 (Apple DTS, diễn đàn developer.apple.com thread 844462 / 813456; sửa ở iOS 27): sheet trình bày từ sâu trong một sheet khác bị dựng lại khi trạng thái trình bày đổi; cách tránh là trình bày từ gốc sheet ngoài. Cũng giải thích vì sao bộ giữ focus 1.3.1176 không cứu được — chính nó bị huỷ theo.
- **Sửa**: `DictEntryEditChildSheet` (mới) — chỗ trình bày sheet con gắn ở **gốc** `DictEntryEditSheet` (`.dictEntryChildSheetHost()`, một `.sheet(item:)` + môi trường `dictEntryChildSheetPresenter`, gắn trước `.sheet` nên không lan vào sheet con; một lúc một sheet con, mở khi còn sheet khác ⇒ log ❌ rồi bỏ; `onDismiss` của từng sheet chạy sau khi đóng xong). `LocalNameFilterSuffixQuickRow` (chip ✓ / "+ X" / "+ Thêm") và `LocalNameFilterReviewAffixRows` (màn Quản lý tiền tố, hậu tố ⇄ màn Thêm / Sửa của nó — chuỗi đóng rồi mở trong `onDismiss` giữ như 1.3.1176) mở qua chỗ đó; không có (hàng nằm ngoài màn Sửa từ) ⇒ tự `.sheet` như trước. Log `🧩 [DictEdit] mở sheet con … / sheet con đã đóng`.
- `handleSave` dời sang `DictEntryEditSheet+List.swift` để file chính dưới 400 dòng.
- Tài liệu: `translation.md` (đoạn màn Sửa từ của lọc name local), `ui-conventions.md` (sheet con trình bày từ gốc sheet ngoài).
- Chưa build (máy Windows), chưa thử trên máy — kiểm bằng log: bấm AA / chạm ô nghĩa ở màn Thêm hậu tố không còn sinh `#tag` mới giữa hai dòng "mở sheet". `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1193] - 2026-12-01

### perf: sheet hub, đĩa nghe nhạc / truyện, sheet "+" và "đang đọc chương này" đo nội dung trước khi mở — trượt lên đúng chiều cao ngay lần đầu

- Anh Bửu 2026-12-01: "tất cả các sheet đều bị chung một lỗi lần đầu mở sheet đầu giật một cái do điều chỉnh chiều cao", "nghĩa là lần đầu tiên sheet vẫn giật à?", "đo trước + nhớ sẽ không giật lần đầu chứ?", rồi duyệt kế hoạch 4 đợt (bỏ cách "tải dữ liệu xong rồi mới mở" — "làm vậy chậm lắm" — thay bằng giữ khung cố định) và "Làm đợt 1".
- **Nguyên nhân còn lại sau 1.3.1191**: `.sheet` của SwiftUI chỉ biết chiều cao nội dung **sau khi** sheet đã trượt lên ⇒ lần mở đầu tiên trên máy (chưa có chiều cao đã nhớ) luôn trượt ở nấc tạm rồi mới co / giãn. Cách các thư viện sheet UIKit làm (FittedSheets, PanModal, `fitToContents` của Expo): tính chiều cao tự nhiên **trước** khi trình bày.
- **Cơ chế mới** (`Views/Common/FittedSheet/`): `PremeasuredSheetController` (`UIHostingController` + `UISheetPresentationControllerDelegate`) dựng nội dung, đo bằng `sizeThatFits` với bề ngang cửa sổ (bố cục gốc `RootLayout` trả chiều cao tự nhiên khi được đề xuất "không giới hạn", trong sheet thì nội dung bám mép trên), gán nấc `Detent.custom` đúng số đó rồi mới `present`. Sau khi mở, nội dung đổi chiều cao ⇒ `invalidateDetents()` trong `animateChanges` (co giãn mượt); số đo lúc sheet còn đang trượt lên để dành tới `viewDidAppear`. Trang lớn trong sheet (Thông báo / màn kiểm tra nguồn của hub, "Từ URL" của sheet "+" Kệ) ⇒ nội dung gọi `premeasuredSheetActions.setLarge` ⇒ nấc large; về trang nhỏ ⇒ đo lại trước rồi co một lần. Hub mở thẳng trang Thông báo ⇒ mở ở nấc large (`startsLarge`). Hub dài hơn màn (mục "Đang chạy" không giới hạn) ⇒ `ViewThatFits` bọc `ScrollView` (`scrollsWhenTall`). Cấu trúc cây không đổi theo trang lớn / nhỏ ⇒ trạng thái SwiftUI của nội dung giữ nguyên. Thanh kéo, bo 16, nền kính `DrawerGlassSheetBackground` do nơi trình bày gắn. Log `📐 [PreSheet] <tên>: đo N (rộng W)` / `nội dung đổi A ⇒ B` / `sang trang lớn`; số đo nhớ theo tên (`SheetHeightMemory`, khoá `PreSheet|<tên>`) chỉ để dự phòng khi đo hỏng.
- `.premeasuredSheet(item:key:…)` / `.premeasuredSheet(isPresented:key:…)` (`PremeasuredSheetAnchor`, `UIViewControllerRepresentable` gắn ở view giữ chỗ): trình bày từ VC trên cùng của **cửa sổ chứa chỗ giữ** (từ `rootViewController` ⇒ `presentedViewController` của container hub / đĩa khác `nil` như trước — `hitTest` dựa vào đó), hạ cờ ⇒ đóng có hiệu ứng rồi mới `onDismiss`, vuốt đóng ⇒ hạ cờ + `onDismiss`, UIKit chưa nhận trình bày ⇒ thử lại 0,1 s × 10 rồi bỏ + hạ cờ (log ❌) để cờ không kẹt "đang mở".
- Chuyển sang: `OverlaySheetHost` (sheet "+" kiểu hub của Chi tiết / Kệ, "đang đọc chương này" — `OverlaySheetPresenter.present(key:_:)` thêm tên sheet), `MediaDiscSheetHost` (sheet nghe nhạc / nghe truyện — gắn lại `modelContainer` vì sheet là `UIHostingController` riêng, không thừa hưởng environment của host), `FloatingHubSheetHost` (sheet hub — trang nhỏ bỏ `ScrollView` + `.fittedSheet`). Nội dung mở được cả hai đường (sheet "+", "đang đọc chương này", sheet nghe) dùng `.premeasuredFallbackChrome()` / `.premeasuredFallbackFitted(_:)` / `.premeasuredFallbackLargePage()` (`PremeasuredFallbackModifier`): trong sheet đo trước không gắn gì, đường lùi `.sheet` (không trình bày được trên viên thuốc) vẫn `.fittedSheet` + thanh kéo + bo + nền kính như 1.3.1191.
- Chưa đụng (đợt 2–4 của kế hoạch): sheet `Form` (đợt 2 — dựng lại bằng hàng `VStack`), màn Sửa từ (đợt 3 — hàng giữ chỗ cao cố định), panel bôi đen Reader / truyện tranh (đợt 4) — vẫn `.fittedSheet` của 1.3.1191.
- Tài liệu: `ui-conventions.md` (mục "Sheet cao vừa nội dung" thêm sheet đo trước), `floating-pills.md` (sheet hub / đĩa / sheet phủ trình bày bằng sheet đo trước).
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1192] - 2026-12-01

### feat: màn Tìm trong chương của Reader mở toàn màn, nút ⌄ bên trái tiêu đề để đóng

- Anh Bửu 2026-12-01: "cho màn hình tìm trong chương cũng full cái nút mũi tên xuống ở bên trái luôn" (duyệt bản diễn đạt).
- `ReaderView`: `ReaderSearchView` trình bày bằng `fullScreenCover` (trước là sheet); `ReaderSearchView` thêm ⌄ trước tiêu đề (`pageTitle(_:leadingIcon:)`, như Lọc name local / Từ điển), bỏ thanh kéo. Không vuốt xuống đóng được nữa; mở màn vẫn tự bật bàn phím vào ô tìm; chạm kết quả vẫn tự đóng và nhảy tới đoạn đó.
- Tài liệu: `ui-conventions.md` (màn toàn màn thay sheet).
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1191] - 2026-12-01

### refactor: một cơ chế chuẩn cho mọi sheet cao vừa nội dung — nhớ chiều cao qua các lần mở app, đổi nấc mượt, hết giật lúc mở

- Anh Bửu 2026-12-01: "tất cả các sheet đều bị chung một lỗi lần đầu mở sheet đầu giật một cái do điều chỉnh chiều cao", "quá nhiều cơ chế 'sheet cao vừa nội dung' thì chuẩn hoá lại 1 cơ chế chuẩn nhất là được", "như fix lỗi giật nhé", "tôi thấy nó đang trượt lên rồi giật một cái tới chiều cao chính xác nhìn khác khó chịu".
- **Nguyên nhân**: bốn cơ chế riêng — `.fittedSheetDetent` (panel bôi đen Reader / truyện tranh), `.fittedScrollSheet` (20 sheet `Form`), `GeometryReader` tự dựng (sheet hub, đĩa nghe nhạc / truyện, sheet "+", "đang đọc chương này"), `DictEntryEditSheet.FittedDetent` (màn Sửa từ) — đều mở ở nấc **tạm** (`.medium`, nấc cũ, 420) hoặc chiều cao chỉ nhớ trong phiên app (hoặc trong `@State` của chỗ trình bày), đo xong mới nhảy (nhảy cụt, không hiệu ứng) ⇒ trượt lên rồi giật.
- **Cơ chế chuẩn** (`Views/Common/FittedSheet/`): `FittedSheetSizer` (luật — lấy từ bộ của màn Sửa từ: nấc lúc mở = chiều cao đã nhớ, chờ trình bày xong mới đổi nấc, theo nội dung hai chiều, giữ nấc lúc bàn phím hiện / có sheet con phủ lên, người dùng kéo `.large` thì để yên; log `📐 [FitSheet] <tên>`) + `SheetHeightMemory` (chiều cao theo tên sheet, **qua các lần mở app**, `UserDefaults` `sheetFittedHeights`) + `.fittedSheet("tên", fallbackDetent:allowsLarge:measuring:)` — đo `.scrollView` (đầu dò UIKit `FittedScrollSheetProbe`, sheet `Form` / `List` / `ScrollView`) hoặc `.content` (nội dung không cuộn, `fixedSize` + `GeometryReader`). Mọi lần đổi nấc bọc `withAnimation(fitAnimation)` ⇒ co giãn mượt. Đầu dò mở xong `FittedSheetOpeningProbe` nhận thêm `ProbeBox` (hỏi "đang bị phủ / đang đóng").
- Chuyển sang: 20 sheet `.fittedScrollSheet` ⇒ `.fittedSheet(_:fallbackDetent:)`; panel Dịch / Xoá từ rác / Copy gốc của Reader + panel Dịch truyện tranh ⇒ `.fittedSheet(_:measuring: .content)` + `.selectionSheetChrome(nền)`; sheet hub (trang nhỏ), đĩa nghe nhạc / truyện, sheet "+" kiểu hub, "đang đọc chương này" ⇒ `.fittedSheet(_:allowsLarge: false, measuring: .content)` (trang lớn đặt `.presentationDetents([.large])` riêng); màn Sửa từ ⇒ `FittedSheetSizer` + `.fittedSheetDetents` (giữ cách đo riêng phần đầu + nội dung để chiều cao không đổi — đầu dò UIKit tính thêm vùng vạch home ~34pt).
- Bỏ: `FittedSheetDetentModifier.swift`, `FittedScrollSheetModifier.swift`, `DictEntryEditSheet+OpeningHeights.swift` (khoá `dictEntryEditOpeningHeights` của 1.3.1189 bỏ, nằm lại vô hại trong `UserDefaults`), `FittedDetent` / `ProbeBox` / `OpeningProbe` riêng của màn Sửa từ, các `@State` / `@Published` chiều cao ở `ReaderView`, `MediaDiscSheetHost`, `ReaderTTSSameChapterPromptHost`, `FloatingHubSheetState`, `ComicDefinitionSheet`.
- Lần mở **đầu tiên trên máy** của mỗi sheet (chưa có chiều cao đã nhớ) vẫn đổi nấc một lần sau khi trượt lên — nay co giãn mượt; các lần sau mở thẳng đúng chiều cao (chỉ đổi khi nội dung khác lần trước).
- Tài liệu: `ui-conventions.md` (viết lại mục "Sheet cao vừa nội dung"), `translation.md` (màn Sửa từ dùng cơ chế chuẩn).
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1190] - 2026-12-01

### perf: mở màn Sửa từ của Lọc name local không còn kẹt main — nhớ danh sách tiền tố / hậu tố đã đọc, hàng Tiền / Hậu tính chip một lần

- Anh Bửu 2026-12-01: "sửa luôn phần đứng 270–410 ms khi mở Sửa từ" (log phiên 1.3.1188: mỗi lần mở màn Sửa từ có hàng Tiền / Hậu tố ⇒ `🐢 [MainHang]` 1 lần 280–410 ms; mở màn Thêm của danh sách thì không).
- **Nguyên nhân (đọc code)**: hàng `LocalNameFilterSuffixQuickRow` đọc danh sách hiệu lực (`LocalNameFilterAffixScopedEntry.effective`) ngay trong `init` — `init` chạy lại **mỗi lượt vẽ** màn Sửa từ (lúc mở vẽ nhiều lượt vì đo / khớp nấc; khối hàng phụ nhận closure nên lượt nào cũng dựng lại) — mỗi lần giải mã JSON lớp riêng Chung + JSON danh sách riêng **mọi truyện** rồi trộn ~1.300 mục, nhân hai hàng; `body` còn quét cả 1.300 mục để dựng chip và tìm dấu ●.
- Sửa: `LocalNameFilterAffixListStore` nhớ bản đã giải mã + đã trộn **theo đúng chuỗi `UserDefaults`** (`ReadCache`, khoá riêng; chuỗi khác — ghi, khôi phục sao lưu, nhập — ⇒ đọc lại, nên vẫn đúng như "đọc mỗi lần"); `LocalNameFilterBookAffixStore.currentTable()` cũng vậy (khoá riêng vì được gọi cả khi đang giữ `lock`). `LocalNameFilterSuffixQuickRow` giữ một ảnh chụp (chip + dấu ● cho tên người / không phải người) trong `@State`, chỉ tính ở lượt vẽ đầu và `reload()` (mở, lưu, danh sách đổi); `init` không đọc gì.
- Bối cảnh "Sửa từ · lọc name" cho dòng `🐢 [MainHang]` (`MainThreadHangMonitor.noteScreen` ở khối hàng phụ) — còn kẹt thì log chỉ đúng màn.
- Chưa đo trên máy (không có công cụ đo ở Windows) — xem lại dòng `🐢 [MainHang]` ở log phiên sau.
- Tài liệu: `translation.md` (hai store danh sách nhớ theo chuỗi lưu).
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1189] - 2026-12-01

### fix: màn Thêm / Sửa tiền tố, hậu tố hết co giãn ngay sau khi mở — nhớ chiều cao lúc mở qua các lần mở app, tách Thêm khỏi Sửa

- Anh Bửu 2026-12-01: "mở thêm hậu tố tiền tố từ sửa từ/quản lý tiền tố hậu tố thì màn hình thêm từ dễ bị nháy (giống như load lại) sau vài giây, tìm nguyên nhân và fix nó" — gửi log phiên bản 1.3.1188 (`TangCongCac-log-1392-20261201-1543`).
- **Nguyên nhân (từ log)**: màn **không** bị dựng lại — mỗi lần mở chỉ một dòng `⌨️ [DictEdit] #mã mở sheet`, không có "hiện lại", không có `mở sheet` lần hai. Màn trượt lên ở nấc **đoán** rồi ~0,6 s sau, lúc trình bày xong, mới khớp nội dung: `📐 Nấc vừa khít lần đầu (sau khi mở xong): 420 ⇒ 539` (lần đầu mỗi phiên app — 420 = nấc tạm mặc định), `539 ⇒ 520` khi mở Sửa ngay sau Thêm, `544 ⇒ 539` khi mở Thêm ngay sau Sửa. Cú co / giãn đó là "nháy như tải lại". Khoá nhớ nấc của màn **Thêm từ một name** trùng màn **Sửa** (cả hai có chữ gốc khác rỗng ⇒ cùng `edit`) nên hai màn đè nấc của nhau; số nhớ chỉ sống trong phiên app.
- Sửa: `FittedDetent.init` tách kiểu mở thành `new` (ô chữ gốc trống) · `source` (thêm từ name) · `edit`; nấc lúc mở theo kiểu màn nhớ qua các lần mở app (`DictEntryEditSheet+OpeningHeights`, `UserDefaults` `dictEntryEditOpeningHeights`, bỏ số ngoài 200–1200, chỉ ghi khi đổi) ⇒ chỉ lần mở đầu tiên của mỗi kiểu màn trên máy mới phải co / giãn. Áp cho mọi màn Sửa từ vừa khít (có hàng phụ hoặc chế độ danh sách).
- Log cũng cho thấy mở màn Sửa từ có hàng phụ thường kẹt main 270–410 ms (`🐢 [MainHang]`); chưa đụng ở bản này.
- Tài liệu: `translation.md` (đoạn nấc vừa khít).
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1188] - 2026-12-01

### feat: từ điển truyện toàn màn có nút ⌄, nút chuyển từ đủ ba đích, thêm tiền tố / hậu tố hỏi lưu riêng hay chung

- Anh Bửu 2026-12-01 (duyệt bản diễn đạt + mockup A–D, popup chọn kiểu hộp giữa màn, toàn màn cho cả ba lối vào): "bỏ R/C trên thêm hậu tố tiền tố, khi nhấn nút thêm hãy hiển thị popup lưu riêng chung để người dùng chọn"; "nút chuyển của mỗi từ trong danh sách vp/name thêm 1 option chuyển qua vp/name chung riêng đang thiếu nữa"; "màn từ điển và các màn con truy cập từ nav của nó hiển thị full", "riêng màn từ điển thêm nút mũi tên xuống bên trái giống lọc name local"; "mở thêm hậu tố tiền tố từ sửa từ/quản lý tiền tố hậu tố thì màn hình thêm từ dễ bị nháy (giống như load lại) sau vài giây, tìm nguyên nhân và fix nó".
- **Thêm tiền tố / hậu tố ⇒ hộp chọn nơi lưu**: màn Thêm có truyện (chip "+ X" / "+ Thêm" ở màn Sửa từ, "+ Thêm" ở màn Quản lý, màn danh sách mở từ truyện) bỏ cụm R | C; bấm "Thêm" ⇒ `LocalNameFilterAffixScopePopup` (Lưu riêng truyện này · R / Lưu chung (mọi truyện) · C / Huỷ, chạm ngoài là huỷ) vẽ **trong** màn Thêm bằng `.overlay` — không trình bày thêm lớp nào (lớp ba từng "hiện rồi tự đóng", 1.3.1176). Phạm vi đã có chữ đó ⇒ hàng mờ + lý do; ô chữ gốc chỉ báo lỗi khi cả hai phạm vi đều không nhận. Thả bàn phím trước khi hộp hiện (ghi là người dùng tắt để bộ giữ focus không focus lại). Log `🧩 [LọcName] Thêm … ⇒ hỏi nơi lưu` / `⇒ riêng truyện | chung`. Màn **Sửa** mục có sẵn giữ cụm R | C (cách chuyển C ↔ R). Phần hộp tách `LocalNameFilterSuffixEditorSheet+ScopePopup` (màn chính 370 dòng).
- **Nút ⇄ ở danh sách VP / Name** (`DictionaryEntryRow`, nhận thêm `dictType`): menu đủ ba đích còn lại — "Chuyển trong Riêng / Chung" (loại kia, cùng phạm vi: Name riêng → VP riêng, VP chung → Name chung custom) rồi "Chuyển qua Chung / Riêng" như cũ; vẫn là sao chép. Danh sách Chung không biết truyện ⇒ menu vẫn mở (trước đó mờ cả nút), mục Riêng chỉ báo "Chưa rõ truyện hiện tại".
- **Từ điển truyện toàn màn**: Reader, truyện tranh, phim mở `BookDictionaryView` bằng `fullScreenCover` (trước là sheet kính); `DictionaryHubView` có ⌄ trước tiêu đề để đóng, màn con đẩy vào cũng kín màn; truyện tranh / phim giữ tông tối; phim đã thôi phát lúc mở ⇒ tự đóng. Lối từ Chi tiết truyện không đổi.
- **Màn Thêm "nháy như tải lại"**: đọc code chưa ra nguyên nhân chắc chắn (soát bộ khớp nấc vừa khít, bộ giữ focus, khoá `id` của sheet, delegate chặn vuốt đóng, các lượt tra nền). Log sẵn có phân biệt được hai khả năng — màn bị dựng lại từ đầu (dòng `⌨️ [DictEdit] #mã mở sheet` mới mà không có "đóng" của mã cũ) hay chỉ đổi chiều cao (`📐 [DictEdit] Nấc vừa khít đổi …`); thêm dòng `⌨️ … hiện lại` khi màn hiện lại. **Chưa sửa** — cần log phiên lúc bị nháy.
- Tài liệu: `translation.md` (Ghim R | C, đoạn mới Từ điển toàn màn + nút chuyển), `ui-conventions.md` (màn toàn màn thay sheet).
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1187] - 2026-12-01

### feat: lọc name — công tắc tiền tố và hậu tố riêng từng name, nút Nhật / Anh chỉ phiên âm phần lõi

- Anh Bửu 2026-12-01: "Cho bật/tắt tiền tố hậu tố riêng" + "Nếu bật tiền tố hậu tố thì chỉ đoán anh nhật phần lõi sau khi tách tiền hậu tố" (duyệt bản diễn đạt; chỗ đặt: hai viên ở hàng viên thuốc).
- **Hai viên "✓ Tiền tố" · "✓ Hậu tố"** thay viên chung "Tiền tố, hậu tố" ở màn Sửa từ của màn duyệt Lọc name local (`LocalNameFilterReviewOptionPills`; hàng không vừa ⇒ nhãn ngắn "Tiền" · "Hậu" · "Nới" qua `ViewThatFits`). Mỗi viên là ghi đè riêng của name: `LocalNameFilterDraft.AutoMeaning.usesPrefixes` / `usesSuffixes` (trường chung `usesAffixes` của gói 1.3.1182 vẫn đọc được: `false` = tắt cả hai; gạt một viên ⇒ `setAffixes` chuyển sang hai trường mới). Mọi lượt ghép lại chép ghi đè qua `AutoMeaning.replacing(meaning:kind:)`.
- `LocalNameFilterMeaningComposer.meaning(usesPrefixes:usesSuffixes:)`: bộ ghép theo từng bộ công tắc, bộ luật với đúng danh sách đang tắt rỗng (`affixSetup`); tắt hậu tố ⇒ không danh xưng (cả danh xưng 1 chữ / lấy từ từ điển). `LocalNameFilterReviewSuffixContext.changeAffixSwitch(flavor:)` (thay `changeUsesAffixes`) ghép lại ngay; lượt ghép lại sau khi sửa một danh sách chỉ bỏ qua name tắt đúng phía đó. Hàng Tiền / Hậu bỏ ● theo viên tương ứng.
- **Nhật / Anh chỉ phiên phần lõi** (`LocalNameFilterPhonetic.split` / `assemble`, `DictEntryEditPhoneticButtons.AffixSource`, môi trường `dictEntryPhoneticAffixes` do màn duyệt đặt): lúc bấm lấy danh sách hiệu lực của truyện, chỉ mục cùng nhóm với name, chỉ phía đang bật ⇒ bóc hậu tố dài nhất ở cuối rồi tiền tố dài nhất ở đầu (lõi ≥ 1 chữ), phiên lõi, gắn nghĩa mục theo vị trí trước / sau: 班森长老 + Anh ⇒ "Benson trưởng lão", 老田中 + Nhật ⇒ "lão Tanaka". Hậu tố trùng kính ngữ Nhật (先生) ⇒ danh sách thắng; kính ngữ không có trong danh sách vẫn "-kun". Luồng AI, họ tộc, tắt cả hai, phần chọn không có mục nào khớp ⇒ phiên cả phần chọn như cũ. Log `🔤 [DictEdit] … (lõi X) ⇒ …`. Sheet con của màn Sửa từ đặt lại môi trường này.
- Tài liệu: `translation.md` (đoạn (d) màn duyệt 1.3.1181), `ui-conventions.md` (nút Nhật / Anh).
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1186] - 2026-12-01

### feat: hub — nút Huỷ ở ô tải / xuất truyện và tải giọng của mục Đang chạy

- Anh Bửu 2026-12-01: "Thêm nút huỷ ở thanh tiến độ ngoài hub" (duyệt bản diễn đạt: chỉ tác vụ đã có đường huỷ).
- `FloatingHubActivity.Item` thêm `cancel` (`Cancel.storyTask` / `.modelDownload`), `FloatingHubActivity.perform(_:)` gọi đúng đường huỷ sẵn có: `DownloadManager.cancelTask` (như nút Huỷ của màn Thông báo) và `ModelDownloadCenter.cancel(id:)` (như nút ■ của sheet chọn giọng). `ModelDownloadCenter.isCancellable` = đích VieNeu + từng giọng NghiTTS; từ điển Nghi không huỷ được ⇒ không có nút. Log `🧭 [Hub] Huỷ …`.
- `FloatingHubActivitySection`: ô thành `HStack { nút chính; nút "Huỷ" }` (nút anh em, khuôn `FloatingHubMenuRow`), nút chữ đỏ `.bordered` cỡ footnote như màn Thông báo, bấm là huỷ ngay; chạm phần còn lại vẫn mở trang Thông báo.
- Nhập truyện, sao lưu / khôi phục, gộp VietPhrase, phiên âm lại: không có đường huỷ ⇒ ô giữ như cũ.
- `.claude/rules/floating-pills.md`: ghi nút Huỷ của mục Đang chạy.
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1185] - 2026-12-01

### chore: thêm skill restate — diễn đạt lại yêu cầu bằng lời của agent, người dùng duyệt rồi mới làm

- Anh Bửu 2026-12-01: "tạo 1 skill diễn tải lại yêu cầu của người dùng bằng lời của bạn, người dùng duyệt bạn mới làm".
- `.claude/skills/restate/SKILL.md`, bản giống hệt ở `.workbuddy/skills/restate/` (WorkBuddy) và `.agents/skills/restate/` (Codex, Antigravity). Gọi: `/restate <yêu cầu>`, `/restate` (lấy yêu cầu gần nhất), `/restate cả phiên` (mỗi yêu cầu có thay đổi đều qua bước này tới khi người dùng tắt).
- Khung diễn đạt: Mình hiểu là / Sẽ làm / Không làm / Mình tự giả định / Còn chưa rõ (tối đa 3, kèm đề xuất) / Xong thì. Hỏi duyệt bằng `AskUserQuestion` (agent không có thì chờ "ok"); lúc chờ chỉ đọc; trả lời lửng không tính là duyệt; giữa chừng phải lệch phạm vi thì dừng xin duyệt phần lệch; duyệt không thay luật xin phép push / xoá dữ liệu. Hơn 3 điểm chưa rõ hoặc dính quyết định lớn ⇒ đề xuất `/grill-me`.
- Skill chỉ chạy khi gọi / khi người dùng nói kiểu "diễn giải lại rồi hẵng làm"; chưa bật mặc định cho mọi yêu cầu (`AGENTS.md` không đổi).
- Không đổi code app.

## [1.3.1184] - 2026-12-01

### feat: bảng tên Nhật thêm lớp A2 học từ 25 gói Name anime bối cảnh Nhật của anh Bửu (công cụ extend_jp_names.py)

- Anh Bửu 2026-12-01: "bộ đoán tên nhật còn hạn chế nhiều tên chưa đoán được, cần mở rộng thêm".
- Nguồn: gói Name / VP anime của anh ở `D:\Study\Epub\Name` (+ `D:\AudioData\Naruto_Name_202605251500.txt`) — Naruto, Bleach, Conan, Kimetsu, Kamen Rider, One Piece, Inuyasha, SAO, Dragon Ball, Doraemon, gói tổng hợp anime. JMnedict không dùng lại (đã bỏ ở 1.3.1165).
- `Tools/lac-export/extend_jp_names.py`: đọc bảng format 1 có sẵn + các gói, học y lớp A (`read_vp` + `learn` của `export_jp_names.py`), hạt giống thêm = mọi họ / tên đang có (tách được 草冠|宗次郎 khi đã biết 草冠); **chỉ thêm** mảnh chưa có (nguồn 0), mảnh đã có và `chars` giữ nguyên; `--eval` (giữ 10 %) / `--holdout=<gói>` (thi cả gói, học từ gói còn lại).
- Đo (đúng = hai từ ghép ra trùng hai từ của gói, không kể thứ tự): 10 % giữ lại (134 tên) đúng trên tổng 41 % ⇒ 50 % (ghép được 68 % ⇒ 79 %); thi cả gói Naruto (227 tên; gói tổng hợp có lẫn tên Naruto) 37 % ⇒ 49 %; Conan 46 % ⇒ 48 %; Kamen Rider 26 % ⇒ 27 %; Bleach 56 % ⇒ 56 %. Lợi chủ yếu cho truyện **cùng bộ** với một gói (fanfic Naruto như truyện Hokage), bộ chưa có gói gần như không đổi.
- Đã đo và gạt: thay cách đọc mecab-ipadic khi gói có ≥ 2 phiếu khác (không đổi tỉ lệ đúng, lại thay nhầm 阿礼 Arei ⇒ Hiroshi, 深海 Fukaumi ⇒ Makoto); chỉ học từ mục "Họ Tên" (bỏ mục một từ) — 10 % giữ lại chỉ lên 44 %.
- Bảng trong app `Sources/Resources/Translation/NameFilterJapaneseNames.json` thay bằng bảng A2: 18.809 họ · 24.015 tên · 2.068 chữ, 1.026.440 byte (bảng cũ 908.683 ⇒ app nặng thêm ~118 KB), sha256 `25b0d50c8a66398d92ece2ce397c136c15330d678f67f35aa6a969446a983bb1`. Bản tham chiếu Python `Docs/Plans/local-name-filter-lac/jp-names-src/jp_names.json` phải thay theo để Python và Swift ghép giống nhau.
- Đưa bảng lên HuggingFace để giảm dung lượng app: anh Bửu hoãn (2026-12-01: "chuyển dữ liệu qua HF làm sau đi, máy này không cài sẵn HF làm phức tạp quá") ⇒ bảng vẫn đóng trong app. Bản nháp đường tải (ghim sha bảng A2, `LACPinnedFile` dùng chung với mô hình Latin, `LocalNameFilterJapaneseNamesGate`) giữ ở nhánh cục bộ `claude/jp-names-hf-later`, chưa đẩy.
- Truyện Hokage đầy đủ không có trên máy này (chỉ có chương 1 ở `D:\AudioData`) ⇒ chưa đo trên truyện.
- `.claude/rules/translation.md` (Ưu tiên tên Nhật): lớp A2.
- Chưa build (máy Windows), chưa thử trên máy — chỉ đổi dữ liệu, cùng định dạng 1 (đã đọc lại: format 1, maxPartLength 3).

## [1.3.1183] - 2026-12-01

### feat: lọc name local tách phần tên 2 chữ của tên người 3–4 chữ (và họ 2 chữ của tên Nhật) thành name riêng khi truyện gọi riêng đủ số lần

- Anh Bửu 2026-12-01: "name nhật 4 chữ hoặc 3 chữ thường là cả họ và tên. lọc name cần chú ý trong đoạn văn có trường hợp gọi chỉ họ và tên không để lấy name các trường hợp đó"; "phần tên trung từ 3-4 chữ cũng thường là họ + tên, nên chú ý trong truyện có dùng tên 1 mình không để lấy tên"; "tất nhiên chỉ quan tâm các tên 2 chữ thôi, nhớ chú ý trường hợp họ đơn và họ kép khác nhau nhé".
- Trước: phần tên đứng riêng gần như luôn rơi — LAC gắn nó là thực thể thì `fragment_of` coi là mảnh của tên đầy đủ (số lần của nó tính cả các lần nằm trong tên đầy đủ nên tên đầy đủ luôn ≥ 60 %), là từ thường của VP thì `dict_common_word`.
- Luật mới `LocalNameFilterGivenNames`, chạy cuối `LocalNameFilterOutputBuilder.withLAC` (sau luật rác + học tên Nhật, trước "Không phải name" / "Loại cần tìm" / "Độ dài name"), trên mọi tên người còn lại kể cả name đã có (trừ tên nằm trong "Không phải name"):
  - tên 3–4 chữ, không danh xưng, không kính ngữ Nhật = họ + tên **đúng 2 chữ**; họ theo Danh sách họ của bộ lọc (`LocalNameFilterDictionaries.surnameLength` — họ kép xét trước họ đơn): 叶凡尘 ⇒ 凡尘, 欧阳明月 ⇒ 明月; 司马懿 = 司马 + 1 chữ ⇒ không tách (không cắt nhầm thành 司 + 马懿); họ đơn + tên 3 chữ ⇒ không tách. Nghĩa Hán-Việt phải một âm một chữ (tên Latin 罗塞尔 = "Russel" không tách);
  - bật "Ưu tiên tên Nhật" và nghĩa là romaji hai từ ⇒ hai nửa theo bảng tên Nhật (chỗ tách của phép ghép ra đúng nghĩa đó, hoặc họ trong bảng có romaji trùng từ đầu), lấy cả **họ** lẫn tên, nửa nào 2 chữ (山中莉野 ⇒ 山中 = Yamanaka, 莉野 = Rino; 春野樱 ⇒ chỉ 春野);
  - phần 2 chữ thành hàng tên người khi: chưa có trong danh sách; không phải name đã có; không trong "Không phải name"; phần tên không phải họ / hậu tố Nhân danh; không hư từ phía LAC; LAC (nếu từng gắn thực thể) gắn tên người nhiều nhất; là từ thường của VP (明月 = "minh nguyệt") thì LAC phải gắn tên người nhiều hơn nhãn thường; đứng **ngoài** mọi name của danh sách chứa nó ≥ "Ít nhất N lần". Nghĩa = nửa tương ứng của nghĩa tên đầy đủ ("Diệp Phàm Trần" ⇒ "Phàm Trần"), cờ đoán theo nửa đó, số lần = số lần đứng riêng.
- `LocalNameFilterTextCounter.standaloneCount(units:outside:)`: đếm không chồng lấn như `count`, bỏ lần nằm trọn trong một lần xuất hiện của cụm chứa nó.
- Log `🔎 [LọcName] Xong` thêm `tách tên N` (`LocalNameFilterEngine.Report.givenAdded`).
- **Chưa đo**: bản tham chiếu Python `Docs/Plans/local-name-filter-lac/` (lacpipe.py + 11 truyện) không có trên máy Windows làm bản này ⇒ chưa chạy 11 truyện; lần đo sau phải chép luật vào `lacpipe.py` trước. Đường lùi "chỉ bộ luật" không chạy luật này.
- `.claude/rules/translation.md`: đoạn "Tách tên".
- Chưa build (máy Windows), chưa thử trên máy.

## [1.3.1182] - 2026-12-01

### feat: lọc name — tiền tố ghép cả tên người Hán, gạch bỏ / hoàn tác ở màn duyệt, gạch chân tiền tố hậu tố, công tắc tiền tố hậu tố từng name, nút phiên âm Nhật / Anh và khối Sửa từ gọn; sheet Kệ cao vừa nội dung; chạm ô nhập lúc bàn phím đang mở không còn tắt bàn phím

- Anh Bửu 2026-12-01 (một lô; giao diện duyệt mockup trước, Sửa từ theo **bản gọn** anh duyệt: "thiết kế giao diện sửa từ gọn lại chút" ⇒ "Duyệt bản gọn, làm tiếp đi").
- **Tiền tố cho nhân danh** ("Tiền tố chưa được áp dụng cho nhân danh của lọc name"): `LocalNameFilterProperNames.prefixed` trước chỉ ghép khi phần sau là tên Latin (老张 ⇒ "Lão Trương" dù chip ● báo đang dùng). Nay tên người có tiền tố Nhân danh ở đầu mà phần sau không ra tên Latin vẫn ghép với tiền tố dài nhất, phần sau được 1 chữ = mục từ điển kiểu tên hoặc âm Hán-Việt (老张 ⇒ "lão Trương", 小鱼 ⇒ "tiểu Ngư"); đường Latin xét trước như cũ; cả từ có trong từ điển vẫn thắng; name không phải người không đổi. `LocalNameFilterMeaningComposer.rulesVersion` 4 ⇒ 5 (gói tạm ghép lại một lần, nghĩa sửa tay giữ). Dấu ● của hàng Tiền tố theo luật mới (tên người còn ≥ 1 chữ). Lời "?" của danh sách Tiền tố sửa theo. Bản Python tham chiếu (`Docs/Plans/local-name-filter-lac/`) không có trên máy Windows ⇒ **chưa** chép sang Python, chưa đo 11 truyện.
- **Gạch bỏ / hoàn tác ở màn duyệt** ("bỏ khỏi lần này … sửa thành gạch bỏ và hoàn tác như bên AI"): ba mục của thùng rác gạch hàng (`AIExtractedName.localStrike` `skipped` / `blockedBook` / `blockedCommon`, chữ lý do nhỏ cạnh badge), bỏ tích, không lưu / xuất, "Chọn hết" bỏ qua, đầu thẻ "· đã gạch N". "Không phải name" chỉ gạch khi store thêm được (`onBlockName` trả `Bool`); ↶ Hoàn tác gỡ cụm khỏi đúng danh sách (`onUnblockName` ⇒ `remove`) rồi bỏ gạch, tích lại nếu name chưa có trong Name / VP. Gói tạm nhớ gạch; mở lại gói giữ gạch + bỏ tích.
- **Gạch chân tiền tố / hậu tố đang áp** (màu nhấn): ở chữ Hán + nghĩa của hàng màn duyệt (`LocalNameFilterAffixHighlight`, suy lúc hiện: mục dài nhất của danh sách hiệu lực khớp đầu / cuối chữ Hán mà nghĩa có đúng nghĩa của nó ở đúng chỗ) và ở hàng chữ gốc + hàng token của màn Sửa từ (môi trường `dictEntryAffixUnderline`, `DictEntryEditAffixUnderline`).
- **Khối Sửa từ gọn** (luồng lọc local): một khối nền nhạt bốn hàng, nhãn cùng hàng — "Loại" + bốn ô; hàng viên thuốc `LocalNameFilterReviewOptionPills` ("✓ Tiền tố, hậu tố" · "Nới Latin" · một `?` chung · "đoán" · ⚙ Quản lý; thay hai hàng công tắc, bỏ `LocalNameFilterReviewLooseRow`); "Tiền" / "Hậu" + chip ("✓ 老 · lão", "● 长老 · trưởng lão", "+ Thêm").
- **Công tắc "Tiền tố, hậu tố" từng name** ("thay đổi là áp dụng theo công tắc ngay"): ghi đè `LocalNameFilterDraft.AutoMeaning.usesAffixes`; tắt ⇒ bộ ghép dùng danh sách hậu tố / tiền tố rỗng (`LocalNameFilterMeaningComposer.meaning(usesAffixes:)`, 陈长老 ⇒ "Trần Trưởng Lão"), ghép lại ngay qua `changeUsesAffixes` (chung khuôn `changeOverride` với "Nới"), gói tạm tự cập nhật theo ghi đè.
- **Nút "Nhật" | "Anh"** cuối hàng aa…AA của mọi màn Sửa từ kiểu từ điển (`DictEntryEditPhoneticButtons` + `LocalNameFilterPhonetic`): phiên âm phần đang chọn bằng bảng tên Nhật (kính ngữ, họ + tên, đoán từng chữ) / mô hình đoán tên Latin (tự tải ~155 KB lần đầu) rồi điền ô nghĩa; không phiên được ⇒ toast.
- **Sheet tuỳ chọn truyện ở Kệ** ("chưa hiển thị height ban đầu … che mất một phần nội dung, làm tự điều chỉnh chiều cao"): `BookActionSheet` bỏ nấc 85% cố định, dùng `.fittedScrollSheet` (cao đúng nội dung, dài hơn màn thì lên nấc cao nhất).
- **Bàn phím mở rồi đóng ở màn Thêm tiền tố / hậu tố** (lần thứ năm): nguyên nhân tìm được trong code (chưa thử máy) — bàn phím đang mở cho ô chữ gốc, chạm vào phần SwiftUI vẽ quanh ô nghĩa (chữ gợi ý, lề) ⇒ ô nghĩa nhận focus rồi bộ "chạm ngoài ô nhập là tắt bàn phím" `endEditing` vì leo cây cha không gặp ô nhập, và lần tắt đó bị ghi "do người dùng" nên bộ giữ focus không cứu. `KeyboardDismissGesture` nay chờ một nhịp rồi bỏ qua khi first responder là ô nhập có khung (±12pt) chứa điểm chạm (log `⌨️ [KeyboardDismiss]`). Dòng "ô nghĩa mất focus … không do người dùng" của `DictEntryEditSheet+FocusGuard` mang ❌ ⇒ ghi cả khi công tắc log tắt (trước giờ chưa bắt được dòng nào vì công tắc tự tắt mỗi lần mở app).
- Trả lời anh (không đổi code): lọc name tiếng Nhật lấy từ VP khi **cả tên** có trong Name / VP (3 lớp) và khi học tên rời từ nghĩa "Họ Tên" romaji của từ điển; ghép họ + tên không tra từng nửa trong VP của anh.
- Tài liệu: `translation.md` (Tiền tố, màn duyệt 1.3.1181), `ui-conventions.md` (sheet vừa nội dung + Kệ, `KeyboardDismissGesture`, nút Nhật / Anh).
- `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`; `DictEntryEditSheet+Rows.swift` đúng 400 dòng. Chưa build (máy Windows), chưa thử trên máy.

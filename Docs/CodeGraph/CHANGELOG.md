# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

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

## [1.3.1181] - 2026-12-01

### feat: sheet nghe truyện — chạm câu đang đọc hay chọn chương ở mục lục cũng đưa Reader tới chỗ đang đọc

- Anh Bửu 2026-12-01: "sheet nghe truyện: bấm vào phần đoạn đang đọc trên sheet/chọn chương trong mục lục của sheet cũng nhảy tới phần đang đọc trong reader".
- **Câu đang đọc** (`TTSQuickControlNowReadingBlock`, tham số mới `onTapQuote`): dòng trích thành nút trơn phủ cả khung 2 dòng, `TTSQuickControlSheet` truyền `onOpenReader` ⇒ y như chạm khối bìa + tên — đóng sheet, Reader của truyện đang mở thì về chương / đoạn đang đọc (`navigateReaderToPlayingChapter`), chưa mở thì mở Reader ở đó (`openCurrentlyPlayingReader`). Vạch tiến độ vẫn kéo để tua như cũ.
- **Chọn chương ở Mục lục** (`TTSQuickTimerChapterList.onSelect` ⇒ `TTSQuickTimerSheet(onOpenChapter:)`): TTS chuyển chương như trước (`jumpToChapter`), rồi `TTSQuickControlSheet` đóng sheet Mục lục, trong `onDismiss` của nó báo `onOpenChapter` ⇒ `MediaDiscSheetHost` đóng sheet nghe, trong `onDismiss` mới đưa Reader tới **đầu chương vừa chọn** (không đóng sheet cha lúc sheet con còn trượt xuống). Hai thông báo gửi kèm `chapterIndex` + `paragraphIndex` 0 vì lúc đó TTS có thể còn đang tải chương (`playingChapterIndex` còn chương cũ); `ShelfView` (nhận `openCurrentlyPlayingReader`) đọc hai khoá này nếu có, không có thì như cũ. Log `💿 [MediaDisc] … đầu chương vừa chọn (N)`.
- Nút chương trước / kế của sheet nghe và chạm bìa ở đầu sheet Mục lục giữ hành vi cũ.
- `.claude/rules/floating-pills.md`: ghi hai lối mới của sheet nghe.
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1180] - 2026-11-29

### fix: màn Thêm của các danh sách chữ Hán chỉ bật bàn phím ô chữ gốc sau khi sheet mở xong và co vừa nội dung, không còn đứng ở nửa màn suốt lúc gõ

- Anh Bửu 2026-11-29 duyệt ("Làm luôn") việc nối tiếp 1.3.1171–1172: từ hai bản đó màn Sửa từ vừa khít không đổi độ cao lúc sheet còn trượt lên và lúc bàn phím đang hiện. Màn **Thêm** của danh sách (Hậu tố, Tiền tố, Không phải name, Danh sách họ, token tùy chọn, bộ chữ của luật — khoá rỗng, ô chữ gốc mở sẵn) focus ô chữ gốc ngay lúc mở ⇒ bàn phím bật giữa lúc sheet còn trượt lên ⇒ độ cao bị giữ ở nấc lúc mở suốt lúc gõ; nấc chỉ được nhớ khi đã khớp, nên lần Thêm đầu của mỗi phiên app luôn đứng ở 420.
- Sửa: `handleAppear` gọi `focusKeyFieldWhenOpened()` (`DictEntryEditSheet+FocusGuard`) thay cho focus ngay. Việc focus chờ trong `ProbeBox.afterOpening`, chạy khi sheet trình bày xong và đã áp nấc vừa khít (`FittedDetent.finishOpening`, đầu dò `viewDidAppear` hoặc hẹn giờ dự phòng 0,8 s); nấc vừa đổi lúc đó thì chờ thêm 0,35 s cho sheet co / giãn xong rồi mới bật bàn phím. Bỏ qua khi sheet đang đóng / bị sheet con phủ, hoặc người dùng đã tự chạm ô chữ gốc / ô nghĩa. Màn không dùng nấc vừa khít giữ cách cũ (focus ở lượt sau).
- Log `⌨️ [DictEdit] #mã focus ô chữ gốc (sheet đã mở xong)`.
- `.claude/rules/translation.md` (Danh sách vế trái chữ Hán): ghi thời điểm focus mới.
- Chưa build (máy Windows); chưa thử trên máy. Thử: Lọc name local ⇒ Danh sách ⇒ Hậu tố ⇒ nút "+" ⇒ sheet Thêm từ co vừa nội dung trước rồi bàn phím mới bật, ô chữ gốc có con trỏ.

## [1.3.1179] - 2026-11-29

### docs: chú thích phiên âm tiếng Nhật ghi đúng số bản 1.3.1178 thay vì 1.3.1176

- Bản 1.3.1178 (phiên âm tiếng Nhật bỏ gạch nối, ティ, tch, VieNeu hàng a) được viết khi đầu CHANGELOG còn là 1.3.1175; hai commit của phiên khác chen vào nên số bản thật là 1.3.1178. Chú thích trong code, `.claude/rules/tts.md` và `Scripts/gen_vieneu_romaji_english_lookalikes.py` sửa "1.3.1176" thành "1.3.1178". Không đổi hành vi.
- `--selftest` của script VieNeu vẫn ĐẠT 51 ca.

## [1.3.1178] - 2026-11-29

### fix: phiên âm tiếng Nhật bỏ hết dấu gạch nối, ティ đọc ti, Matcha đọc mat cha, VieNeu tách âm kép hàng a như các trình đọc khác

- Anh Bửu 2026-11-29, sau khi xem bảng phiên âm đầy đủ: "Sửa luôn, và đảm bảo đừng có dấu gạch nối làm gì nhé. Áp dụng chung tất cả tts và mục dùng đến phiên âm nhật nhé" (hai chỗ lệch Javis báo: ティ đọc "chi", chữ "tch" không phiên âm).
- **Không còn dấu gạch nối**: bảng `JapaneseTransliterator.romajiToViSyllable` viết âm kép bằng dấu cách ("ki a", "ki ô"), `appendingFinal` tách bằng dấu cách ("ki un"), `transliterateRomaji` ghép âm tiết bằng dấu cách. Từ nối có phần đọc kiểu Nhật ghép bằng dấu cách: `TTSJapaneseTextTransliterator` (vtts / Siri / Google / tiện ích) và `transliterateToken` của NghiTTS — "Sasuke-kun" → "xa xu kê kun"; gạch nối giữa hai phần không phải tiếng Nhật ở NghiTTS giữ như cũ. Chip gợi ý và Phiên âm lại vốn đã bỏ gạch (`stripSyllableDashes`), VieNeu vốn ghép bằng dấu cách.
- **ティ / トゥ** (`ti` / `tu`) đọc "ti" / "tu" thay vì "chi" / "chu" (trùng ち / ちゅ): パーティ "pa ti".
- **"tch" là âm ngắt** như phụ âm đôi: `transliterateRomaji` và `ForeignScriptClassifier.simplifySokuon` nhận "tch" ⇒ Matcha "mat cha", kotchi "kôt chi", Itchō "it chô" (trước giữ nguyên chữ vì "t" đứng một mình không cắt được). Kana っ trước ち viết "t" theo Hepburn (マッチャ → "matcha"); cách viết "cch" cũng ra âm cuối "t".
- **VieNeu theo cùng luật âm kép**: hàng a của âm ghép (`VieNeuRomajiSyllabifier.phonemes`) từ `kˈiə` (nguyên âm đôi, nghe "ki ơ") thành hai âm tiết `kˈi ˈaː` như hàng o; hàng u giữ `kˈiw`. VieNeu vốn đọc "ti" và "tch" đúng. Bản chép Python `Scripts/gen_vieneu_romaji_english_lookalikes.py` sửa theo + thêm ca Byakuya, Hyakki, `--selftest` ĐẠT 51 ca; danh sách loại trừ không cần sinh lại (luật cắt âm tiết không đổi).
- Mô phỏng Python trên bảng thật: không giá trị nào còn "-"; Byakugan "bi a ku gan", Kyōto "ki ô tô", Konnyaku "kôn ni a ku", Matcha "mat cha", pati "pa ti", Hyakki "hi ac ki", Sapporo "xap pô rô"; Sasuke, Hokkaido, Konnichiwa không đổi.
- `.claude/rules/tts.md`: ghi luật bảng âm chung + không gạch nối.
- Chưa build (máy Windows), chưa nghe thử trên máy.

## [1.3.1177] - 2026-11-29

### fix: màn Sửa từ không tự focus lại ô nghĩa lúc đang đóng sau Lưu hay vuốt xuống, Sửa từ không vẽ lại giữa lúc chuyển Quản lý ⇄ Thêm / Sửa, lưu lại gói đã lưu cộng dồn số đã lưu

- Gia cố cho 1.3.1176 (rà lại trước khi đẩy, chưa thử máy, chưa build — máy Windows).
- Bộ giữ focus ô nghĩa (`DictEntryEditSheet+FocusGuard`): `isClosing` trước chỉ bật ở `onDisappear` — tới sau lượt focus lại 0,15 s ⇒ ô nghĩa mất focus vì sheet đang đóng (vuốt xuống trong 1 s sau khi chạm ô nghĩa; Lưu khi tắt "chạm ngoài là tắt bàn phím" nên không có lần chạm nào được ghi; `dismiss()` riêng của `LocalNameFilterSuffixEditorSheet` — hỏi ghi đè, "Về bản gốc") có thể bị coi là "không do người dùng" rồi bàn phím bật lên lại lúc sheet đang trượt xuống. Nay: `ProbeBox.isDismissing` (gốc cây bộ điều khiển `isBeingDismissed`) chặn cả lúc quyết định lẫn trong lượt focus lại; Lưu của màn Sửa từ (từ điển + danh sách) đi qua `closeAfterSave()` — bật `isClosing` rồi mới `dismiss()`.
- `LocalNameFilterReviewAffixRows`: `onDismiss` của màn Quản lý (khi đang chuyển sang màn Thêm / Sửa) và của màn Thêm / Sửa (mở lại màn Quản lý) không tăng `revision` nữa — mọi lần ghi đã tăng qua `changed()`; tăng ở đó làm màn Sửa từ vẽ lại đúng lúc trình bày sheet kế tiếp. Màn Quản lý đóng hẳn vẫn tăng như cũ.
- `LocalNameFilterHistoryStore.markSaved`: lượt đã lưu rồi (gói đã lưu mở lại được từ 1.3.1176) lưu thêm ⇒ cộng dồn, trần = số name lọc được — "Đã lưu 50 / 80" lưu thêm 3 ⇒ "53 / 80" thay vì tụt về "3 / 80" (lưu lại chính các name cũ bằng Gộp có thể làm số này cao hơn thực tế, không quá số lọc được).
- `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1176] - 2026-11-29

### fix: màn Thêm / Sửa tiền tố hậu tố chọn từ màn Quản lý không còn là sheet lớp ba (Quản lý đóng rồi mở lại), ô nghĩa tự focus lại khi mất bàn phím ngay sau lần chạm đầu, Lưu ở lọc name local vẫn giữ gói tạm

- Anh Bửu 2026-11-29: hai bản 1.3.1171 (màn Thêm / Sửa mở từ màn Quản lý "hiện rồi tự đóng") và 1.3.1172 (màn Thêm / Sửa mở từ màn Sửa từ "lần đầu bấm vào ô nhập nghĩa bàn phím hiện lên rồi bị tắt") "hoàn toàn chưa fix được"; thêm: "dù lưu hay không vẫn giữ lại danh sách name, tối đa vẫn 5 bộ". Hai bản trước đều sửa theo suy đoán từ code; lần này không đoán thêm một nguyên nhân nữa mà đổi cấu trúc + chữa triệu chứng + ghi log. Chưa có log phiên lúc lỗi (máy anh chưa gửi), chưa build (máy Windows), chưa thử máy.
- **Bỏ sheet lớp ba** (Sửa từ ⇒ Quản lý ⇒ Thêm / Sửa): cùng màn Thêm / Sửa mở từ chip ✓ ở hàng Tiền tố / Hậu tố (lớp hai) thì không tự đóng ⇒ chênh nhau ở độ sâu. `LocalNameFilterAffixManagerView` không tự trình bày màn sửa nữa: chạm chip / "+ Thêm" ⇒ `onEdit(EditRequest)`; `LocalNameFilterReviewAffixRows` đóng màn Quản lý, trong `onDismiss` của nó (sau khi đóng xong, không trong cùng lượt với lệnh đóng) mở `LocalNameFilterAffixManagerEditor` (file mới — phần dựng màn sửa + lưu + về bản gốc chuyển từ màn Quản lý) ở lớp hai, gắn trên một view khác với sheet Quản lý; đóng màn sửa (lưu hay vuốt) ⇒ mở lại màn Quản lý với danh sách mới. Đổi trải nghiệm: màn Quản lý trượt xuống lúc sửa rồi trượt lên lại. Log `🧩 [LọcName]` mỗi bước (mở Quản lý, yêu cầu sửa, Quản lý đóng ⇒ mở màn sửa, màn sửa đóng ⇒ mở lại Quản lý; chip của hàng Tiền tố / Hậu tố).
- **Sheet bị phủ thì đứng yên** (`DictEntryEditSheet+FittedDetent`): `ProbeBox` giữ bộ điều khiển của `OpeningProbe`, `isCovered` = gốc cây bộ điều khiển có `presentedViewController` (sheet con, alert). Bị phủ ⇒ màn Sửa từ bỏ qua `keyboardWillShow` (bàn phím của sheet con — từ 1.3.1172 màn bên dưới ghi `@State` và vẽ lại ngay giữa lúc bàn phím của sheet con trượt lên) và giữ nấc; số đo áp khi sheet con đóng (`waitUntilUncovered` hỏi lại mỗi 0,4 s). `keyboardWillHide` vẫn nhận để trạng thái không kẹt "đang hiện".
- **Bỏ nền tự tắt bàn phím của màn Sửa từ** (`.background(Color.clear…onTapGesture { dismissOnTapOutsideIfEnabled })` trên nội dung `ScrollView`): nó gửi `resignFirstResponder` mà không lọc chạm vào ô nhập; chạm ngoài ô nhập đã có bộ chung `KeyboardDismissGesture` ở tầng cửa sổ (cùng tuỳ chọn "Không tắt bàn phím", bỏ qua chạm vào ô nhập).
- **Bộ giữ focus ô nghĩa** (`DictEntryEditSheet+FocusGuard`, file mới; ô nghĩa gắn `@FocusState isMeaningFocused`): chỉ màn Sửa từ vừa khít (có hàng phụ / chế độ danh sách). Ô nghĩa mất focus ≤ 1 s sau khi nhận mà không do người dùng (chạm ngoài ô nhập hay nút đóng bàn phím của thanh công cụ trong 0,5 s trước — `KeyboardDismissGesture.noteUserDismiss` / `recentUserDismiss`, mới), không chuyển sang ô chữ gốc, sheet không đang đóng, không bị sheet con phủ ⇒ focus lại sau 0,15 s, tối đa 2 lần mỗi lần mở. Log `⌨️ [DictEdit] #mã` (mã ngắn mỗi lần mở): mở / đóng sheet, ô nghĩa nhận / mất focus kèm số ms + lý do ("do chạm ngoài ô nhập (lớp view)", "không do người dùng"…), "⇒ tự focus lại". Nghi vấn còn chưa đụng: thanh công cụ bàn phím tạo `UIHostingController` lười rồi `reloadInputViews()` ở lần focus đầu (`KeyboardTextToolbarInstaller`).
- Hàng chip Tiền tố / Hậu tố và nút ⚙ thả bàn phím của màn Sửa từ (`hideKeyboard()`) trước khi phủ sheet lên, như Kệ 1.3.1173.
- **Lưu xong vẫn giữ gói tạm**: `LocalNameFilterSheet.save` thành công ⇒ `LocalNameFilterDraftStore.upsert` gói của màn duyệt (trước: `delete`), Lịch sử lọc vẫn "✓ Đã lưu X / Y". `LocalNameFilterHistorySnapshot.Status.saved(count:draft:)` mang gói nếu còn, `openableDraft` (chưa lưu hoặc đã lưu còn gói) ⇒ hàng có ›, chạm mở lại màn duyệt (ô tích đặt lại theo Name / VP hiện tại như 1.3.1142 — name vừa lưu tự bỏ tích). Không tính vào "M chưa lưu". Kho vẫn tối đa 5 gói / truyện, tính cả gói đã lưu (gói đã lưu đẩy được gói chưa lưu cũ hơn ra). Xoá dòng đã lưu còn gói ⇒ hỏi lại có nói gói cũng bị xoá. Lời "?" của Lịch sử lọc sửa theo.
- Tài liệu: `ui-conventions.md` + `translation.md` + chú thích `+FittedDetent` ghi rõ nguyên nhân nêu ở 1.3.1171 / 1.3.1172 **chưa xác nhận** (hai bản không ăn trên máy); thêm luật "không trình bày sheet lớp ba" (khuôn `LocalNameFilterReviewAffixRows`).
- `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`; `DictEntryEditSheet.swift` đúng 400 dòng.

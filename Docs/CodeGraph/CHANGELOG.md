# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1251] - 2026-12-07

### feat: tiền tố / hậu tố Lọc name local tách danh sách riêng theo Phân loại, lưu chữ đã có là cập nhật nghĩa + vị trí, chọn được cả name

- Lời anh Bửu:
  - "Ví dụ tôi muốn lưu vào nhân danh nhưng nó có trong địa điểm thì cũng bị chặn"
  - "nếu lưu lại từ đã có trong danh sách thì sửa nghĩa thành nghĩa mới và vị trí trước sau mới thôi chứ không được chặn"
  - "bỏ chặn nếu người dùng muốn lưu tiền tố hậu tố hết nguyên từ"
  - "Mỗi phân loại thì có danh sách tiền tố hậu tố riêng, lưu file riêng đi"
- Lựa chọn đã duyệt:
  - Cùng chữ có thể nằm ở nhiều loại.
  - Ghép nghĩa "Chỉ đúng loại".
  - Mỗi danh sách lưu bằng khoá cài đặt riêng.
- **Lưu trữ theo loại**:
  - Chung: `localNameFilterSuffixOverrides` / `localNameFilterPrefixOverrides` + `Place` / `Sect` / `Term` / `Person`.
  - Riêng truyện: `localNameFilterBookSuffixes` / `localNameFilterBookPrefixes` + tên loại.
  - Khoá viết thường chữ đầu nên Backup tự gói.
  - File gốc vẫn một file, lúc đọc mới tách theo loại.
- **Dữ liệu cũ** (khoá chung mọi loại, kể cả khôi phục Backup cũ) tự tách lúc đọc lần đầu (`migrateLegacyIfNeeded`, log `🗂️`):
  - mục gốc bị đổi loại thành bản ẩn ở loại cũ + mục thêm ở loại mới;
  - JSON hỏng thì ghi `❌` và bỏ khoá cũ.
- **Một mục = chữ + loại** (`LocalNameFilterSuffixEntry.ItemKey`). Bộ đọc file bỏ trùng theo chữ + loại; Riêng chỉ thắng Chung khi cùng chữ cùng loại.
- **Không chặn trùng nữa**:
  - `keyError` chỉ còn luật chữ (1–6 chữ Hán).
  - Lưu chữ đã có trong danh sách của loại đó là cập nhật nghĩa + vị trí. Màn Sửa từ báo cam "Đã có X ở <loại> — lưu sẽ cập nhật nghĩa, vị trí" (`DictEntryEditListMode.existingNotice`, `LocalNameFilterSuffixEditorSheet+Existing`).
  - Hộp chọn nơi lưu không còn hàng mờ; hàng ghi "Đã có: … · sẽ cập nhật nghĩa, vị trí".
  - Sửa mục mà đổi chữ / loại trùng một mục khác cùng phạm vi thì cập nhật mục đó, bỏ mục đang sửa.
  - Đổi Loại khi sửa là chuyển mục sang danh sách của loại mới.
  - R → C vẫn hỏi "Ghi đè …?" khi Chung đã có chữ đó cùng loại.
- **Chọn cả name** làm tiền tố / hậu tố: bỏ chặn ở `LocalNameFilterAffixListFlavor.sourceKeyError`. Mục đó không đổi nghĩa chính name ấy, vì ghép nghĩa cần còn ≥ 1 chữ.
- **Ghép nghĩa chỉ đúng loại**:
  - Name chỉ dùng danh sách của loại nó (`LocalNameFilter.Kind.affixKind`; họ tộc không có), nên 青云宗 xếp Địa danh không còn ăn 宗 = tông của Tổ chức.
  - Bảng ghép theo loại ở `LocalNameFilterSetup`, `LocalNameFilterProperNames`, `+Latin`, `LocalNameFilterMeaningBuilder`.
  - `rulesVersion` = 6, nên mọi gói tạm ghép lại một lần.
- **Màn duyệt theo loại đang chọn**:
  - Hàng Tiền / Hậu: chip ✓, dấu ●, chip "+". Chữ đã có ở loại khác vẫn được gợi ý.
  - Gạch chân `LocalNameFilterAffixHighlight` nhận loại của name.
- **Màn danh sách / màn Quản lý**:
  - Xoá, "Về bản gốc" và "bị che" tính theo chữ + loại.
  - Chip "Tất cả" gộp mọi loại.
  - Nhập file giữ định dạng `chữ=nghĩa|loại|vị trí`, mỗi dòng vào đúng danh sách của loại nó.
  - "Khôi phục mặc định" áp cả bốn loại.
- File gốc không có chữ nào trùng giữa hai loại (đếm bằng Python), nên bộ dò name không đổi.
- Rules: `name-filter.md` (đoạn "Mỗi Phân loại một danh sách tiền tố / hậu tố"), `name-filter-engine.md` (tên Latin).
- Chưa build được (Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1250] - 2026-12-07

### fix: TTS offline đọc ngày gạch nối "Ngày 5-8-2020" thành ngày đủ thay vì khoảng tháng

- Anh Bửu chọn "Sửa cả hai bên" cho lỗi còn sót của 1.3.1247, rồi duyệt plan chung iOS / Android: "Ngày 5-8-2020" (gạch nối, ngày ≤ 12) bị luật khoảng tháng đọc "Ngày tháng năm đến tháng tám năm …" — luật khoảng (`dateRanges`) chạy trước ngày đủ (`fullDates`).
- `VietnameseReadingRegex.monthRangeYear`: nhóm 1 bắt thêm "ngày" — `(?:(?<!\p{L})(tháng|Tháng|THÁNG|ngày|Ngày|NGÀY)\s+)?(\d{1,2})\s*[-–—]\s*(\d{1,2})\s*[/-]\s*(\d{4})`, số nhóm giữ nguyên.
- `VietnameseTextNormalizer+Dates` (`monthRangeIsDashedFullDate`): nhóm 1 là "ngày" (ba kiểu viết) **hoặc** không có nhóm 1 mà chuỗi khớp có đúng hai gạch ASCII `-` ⇒ đọc ngày đủ "<chữ đã bắt, không có thì "ngày"> … tháng … năm …"; ngày sai ⇒ giữ nguyên (không rơi xuống khoảng tháng). Còn lại ("tháng 5-8-2020", "3-5/2020") ⇒ khoảng tháng như cũ. Đọc thẳng ở luật khoảng thay cho để `fullDate` lo vì vtts để runtime đọc ngày đủ mà runtime chỉ hiểu dấu `/`.
- Đổi theo: "5-8-2020", "Hôm 5-8-2020", "từ 1-8-2020 đến 5-8-2020", "5 - 8 - 2020" ⇒ ngày đủ; "ngày 3-5/2020", "ngày 5-8/2020" (trước đọc "ngày tháng ba đến tháng …") ⇒ ngày đủ. vtts: "20-11-2026", "Ngày 20-11-2026" trước đọc "20-tháng mười một năm …" (runtime không đọc ngày gạch nối, luật tháng / năm cắt đuôi) ⇒ nay đọc đúng.
- Gạch dài: "5–8-2020" chỉ còn là khoảng tháng với vtts; NghiTTS / VieNeu đổi gạch dài thành `-` ở `quotesAndDashes` trước luật ngày ⇒ thành ngày đủ.
- Không đổi: "tháng 3-5/2020", "Tháng 3-5/2020", "3-5/2020", "ngày 5-7/8/2020", "Sinh ngày 1/2/2000", "ngày 20/11/2026", các ca của 1.3.1247.
- Còn lỗi cũ, chưa sửa: "ngày 5-13-2020" ⇒ đọc "ngày năm tháng một" rồi "3-2020" (luật ngày / tháng cắt "5-1"), "ngày20/11/2026" (dính chữ) ⇒ "ngàyngày …", "tháng 13-15/2020", "1990-12-2020".
- Rules: `tts.md` (gạch "Profile").
- Kiểm bằng mô phỏng Python cùng chuỗi regex và thứ tự luật (`\p{L}` thay bằng `[^\W\d_]`). Chưa build được (Windows), chưa nghe thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1249] - 2026-12-07

### feat: số của token `<n>` từ 5 chữ số hiển thị có dấu cách hẹp ngăn hàng nghìn, giọng đọc vẫn nhận số liền

- Anh Bửu: "Số dịch bằng luật rule dịch nếu là số lớn khá khó nhìn do không có sự phân tách cụm số. Nhưng nếu làm phân tách thì sợ tts đọc không đúng. Tìm giải pháp", rồi gạt dấu ".": "Không được có rule . Mà, hiển thị vậy sao phân được. Hơn nữa tôi nghiên về hiển thị khác nghe" (rule của anh in "." làm dấu thập phân). Duyệt mặc định: không công tắc, ngưỡng 5 chữ số, NghiTTS / VieNeu đọc được từ 1.000 tỷ.
- `QuickTranslationNumberGrouping` (mới): chèn U+202F (dấu cách hẹp không ngắt dòng) mỗi 3 chữ số cho số từ 5 chữ số — 一亿两千万 ⇒ "120 000 000", 两万四千年 ⇒ "24 000 năm"; số đến 4 chữ số giữ liền (两千零二十年 ⇒ "2020 năm"). `QuickTranslationNumberFormatter.renderNumeral` gọi cho số `<n>` đổi từ chữ Hán có bậc, kể cả từng số của dạng liệt kê ("10 000, 20 000"); chữ số Ả Rập có sẵn trong chữ gốc và số đọc từng chữ số (二〇二〇) giữ nguyên văn.
- Giọng đọc nhận số liền: `TTSReplacementManager.applyReplacements` (mọi giọng nhận chữ chunk qua đây) bỏ dấu ngăn nằm **giữa hai chữ số** ngay đầu hàm — trước luật thay thế và trước `TTSNumberSeparatorMode` (nó coi khoảng trắng giữa hai số là chỗ ngắt cụm ⇒ sẽ đọc "120, 000, 000"). Highlight tính trên chữ hiển thị nên không lệch.
- `TTSParagraphBuilder`: đường lùi cắt chunk ở khoảng trắng bỏ qua U+202F ⇒ không cắt đôi một số.
- `VietPhraseTokenizer`: số có dấu ngăn là **một** token (như số thập phân `14.8`, `groupedNumberEnd`) — chữ do rule viết lại được tách từ lại rồi nối bằng dấu cách, tách ở dấu ngăn là ra "120 ‹dấu› 000" (hiển thị vỡ, giọng đọc không bỏ được dấu).
- `VietnameseNumberSpeller` (NghiTTS, VieNeu): từ 1.000 tỷ trở lên đọc tiếp phần trước "tỷ" — 10¹² ⇒ "một nghìn tỷ", 10¹⁶ ⇒ "mười triệu tỷ", 10¹⁸ ⇒ "một tỷ tỷ" — thay vì từng chữ số (万亿 = 10¹² của `<n>`). vtts tự đọc tới 15 chữ số, không đổi.
- Hệ quả: Tìm trong chương gõ "120000000" không khớp "120 000 000"; tên chương do rule dịch in số ≥ 10 000 cũng có dấu ngăn; chỗ hiện chữ của giọng đọc (câu đang đọc ở sheet nghe) thấy số liền.
- Không đổi: `<y> <h> <d> <m>`, số do VietPhrase dịch, bản Android (repo riêng).
- Rules: `translation.md` (đoạn Token số lớn `<n>`), `tts.md` (đoạn thay thế từ theo token).
- Chưa build được (Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1248] - 2026-12-07

### feat: hàng Tiền / Hậu ở màn Sửa từ của Lọc name local chỉ hiện tiền tố / hậu tố thuộc Phân loại đang chọn

- Anh Bửu: "Thanh tiền tố hậu tố chỉ được hiển thị tiền tố hậu tố trong danh sách thuộc phân loại đang chọn".
- `LocalNameFilterSuffixQuickRow`: chip ✓ (mục có sẵn trong danh sách hiệu lực của truyện) chỉ hiện khi loại của mục = Phân loại đang chọn của name (`kind`) — name Nhân danh chỉ thấy tiền tố / hậu tố Nhân danh, Địa danh chỉ thấy Địa danh… Cùng cách lọc với nguồn bóc lõi của cụm nút dịch (`phoneticAffixes`, 1.3.1187 / 1.3.1245).
- Ảnh chụp chip vẫn tính cho mọi loại một lần (`reload`), `body` lọc theo `kind` ⇒ đổi Phân loại tại chỗ là hàng đổi ngay, không đọc lại danh sách.
- Không đổi: chip "+ X" (đoạn đầu / cuối chưa có trong danh sách — chữ đã có ở loại khác vẫn không gợi ý thêm), "+ Thêm", dấu ● (vẫn theo bộ ghép: Nhân danh ⇄ tên người, ba loại còn lại ⇄ name không phải người), bộ ghép nghĩa, màn Quản lý tiền tố, hậu tố.
- Trường hợp biên: name không phải người mà phần đang ghép nghĩa là mục khác loại (vd name Địa danh, hậu tố 宗 loại Tổ chức) ⇒ chip đó ẩn khỏi hàng; gạch chân ở hàng chữ gốc vẫn chỉ ra phần đang áp, sửa ở màn Quản lý.
- Rules: `name-filter.md` (đoạn luồng Reader, câu hai hàng Tiền / Hậu).
- Chưa build được (Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1247] - 2026-12-07

### fix: TTS offline đọc ngày tháng không còn lặp "ngày ngày" / "tháng tháng"

- Phát hiện khi thử bộ đọc chữ của bản Android (Kotlin chép từ Swift, cùng regex): "ngày 20/11/2026" đọc "ngày ngày hai mươi tháng mười một …", "Ngày 20-11-2026" ⇒ "Ngày ngày …", "tháng 3-5/2020" ⇒ "tháng tháng ba đến tháng năm …". Anh Bửu bảo sửa cả iOS, regex hai bên giống nhau.
- Nguyên nhân: bản đọc của `fullDate`, `monthRangeYear` luôn mở đầu bằng "ngày" / "tháng" nhưng regex không nuốt chữ đó khi nó đứng ngay trước. Rà cùng file thấy thêm hai chỗ cùng lỗi: `dayMonthWord` ("ngày 5 tháng 8" ⇒ "ngày ngày năm tháng tám") và `monthYear` chỉ nuốt "tháng" viết thường ("Tháng 8/1999" ⇒ "Tháng tháng tám …").
- `VietnameseReadingRegex`: bốn regex thêm nhóm 1 tuỳ chọn — `(?:(?<!\p{L})(ngày|Ngày|NGÀY)\s+)?` cho `fullDate`, `dayMonthWord`; `(?:(?<!\p{L})(tháng|Tháng|THÁNG)\s+)?` cho `monthRangeYear`, `monthYear` (giữ chặn `(?<![\d/])` ở đầu mẫu). Ba kiểu hoa / thường viết rõ thay cho `(?i)` để bản Kotlin chép y được.
- `VietnameseTextNormalizer+Dates`: chỉ số các nhóm số dời +1; bản đọc mở đầu bằng đúng chữ đã bắt (giữ hoa / thường), không bắt được thì "ngày" / "tháng" như cũ (`leadingWord`).
- Không đổi: "Sinh ngày 1/2/2000", "ngày 5-7/8/2020", "tháng 8/1999", "ngày 5/8", "Hôm 20/11/2026" ⇒ "Hôm ngày hai mươi …". vtts: runtime vẫn tự đọc ngày đủ và ngày / tháng; phần Swift đổi với vtts là khoảng tháng ("tháng 3-5/2020") và "Tháng 8/1999".
- Còn sót, chưa sửa (lỗi khác): "ngày 5-8-2020" (gạch nối, ngày ≤ 12) bị `monthRangeYear` đọc thành khoảng tháng "ngày tháng năm đến tháng tám năm …".
- Rules: `tts.md` (gạch "Profile").
- Kiểm bằng mô phỏng Python cùng chuỗi regex và thứ tự luật (`\p{L}` thay bằng `[^\W\d_]`). Chưa build được (Windows), chưa nghe thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1246] - 2026-12-06

### feat: mục lục Reader cập nhật lỗi ⇒ nút đỏ gộp ↻ Lỗi | la bàn ở đầu panel Mục lục, mở link lỗi bằng trình duyệt rồi tự thử lại

- Anh Bửu: "khi load danh sách chương mới ở reader nếu có lỗi hãy thêm nút mở bằng browser và … thử lại như ở chi tiết", "Làm cho hiển thị lỗi gọn hơn"; chọn kiểu B ở mockup https://claude.ai/artifact/R5UU5XQpFc8JAbYpKwbPvY.
- View mới `ReaderTOCRefreshErrorPill` ở ô `accessory` của `ChapterTOCPanelHeader`, trước nút sắp xếp: viên thuốc cao 28 nền đỏ mờ (vùng chạm 36), "↻ Lỗi" = thử lại (`refreshChapters`, cùng nút ↻ cạnh bìa), vạch ngăn, la bàn = mở link lỗi. Đỏ theo nền đọc: Tối #FF453A nền 16 %, sáng / trầm ấm #D70015 nền 10 %. Lỗi trước khi gọi nguồn (thiếu tiện ích, sai đường dẫn) ⇒ chỉ "↻ Lỗi". Đang thử lại ⇒ viên thuốc ẩn, ↻ cạnh bìa thành vòng xoay.
- Bỏ dòng chữ đỏ "Lỗi cập nhật: …" dưới bìa; lý do lỗi chỉ ở toast (đã có).
- `ReaderChapterListView+Refresh`: dựng link trong `catch` bằng `SourceErrorLink.resolve(from:fallback:host:)` (URL fetch lỗi ⇒ fetch cuối ⇒ URL chi tiết truyện, như "Tải lại lỗi" của Chi tiết). `.errorLinkBrowser` gắn ở sheet mục lục: đóng trình duyệt ⇒ chép cookie, toast "Đang thử lại…", cập nhật lại mục lục.
- Trình duyệt mở từ sheet vẫn làm `ReaderView` nằm dưới sheet chạy `onDisappear` (cùng kiểu `LocalNameFilterSheet` từng gặp) ⇒ sheet báo `onErrorLinkBrowserChange(true)` trước khi mở, `false` khi đóng (qua `ReaderChapterListHost`, closure không vào `==`); `ReaderView` giữ `tocErrorBrowserCoversReader` và bỏ `shutdown` + bootstrap lần hiện lại như với link lỗi tải chương.
- Rules: `extensions-js.md` (đoạn "Mở link lỗi"), `ui-conventions.md` (Mục lục & thẻ Chi tiết).
- Chưa build được (Windows), chưa thử trên máy.

## [1.3.1245] - 2026-12-06

### feat: nút QT và EN / VI tiện ích ở màn Sửa từ của Lọc name local chỉ dịch phần lõi rồi ghép lại tiền tố / hậu tố

- Anh Bửu: "Nút dịch của phần lọc name hãy chỉ dịch lõi rồi ghép lại". Trước đây chỉ hai nút Nhật / Anh bóc tiền tố / hậu tố (1.3.1187); QT và cặp EN / VI của tiện ích dịch cả phần đang chọn.
- `MeaningTranslateButtonRow.run` hỏi nguồn `dictEntryPhoneticAffixes` cho **mọi** nút (lúc bấm), tách bằng `LocalNameFilterPhonetic.split` (hậu tố dài nhất ở cuối, rồi tiền tố dài nhất ở đầu, lõi ≥ 1 chữ); QT dịch `core` bằng `translateTerm`, tiện ích dịch `core` bằng `TranslationExtensionRunner.translateText`, rồi `Split.assemble` gắn nghĩa mục theo vị trí trước / sau — 班森长老 ⇒ QT "Ban Sâm trưởng lão", EN "Benson trưởng lão" (nghĩa mục là nghĩa tiếng Việt của danh sách, kể cả nút EN).
- Phạm vi giữ như Nhật / Anh: chỉ màn Sửa từ mở từ màn duyệt Lọc name local, chỉ khi name bật công tắc Tiền tố / Hậu tố, chỉ mục cùng nhóm; không bóc được mục nào hoặc nơi khác (panel Dịch, Sửa từ VP / Name, danh sách Hậu tố, Họ…) ⇒ dịch cả phần chọn như cũ. Lõi dịch ra rỗng ⇒ toast không dịch được, ô nghĩa giữ nguyên.
- Log `🌐 [MeaningTranslate] … (lõi X) ⇒ …` cho tiện ích; QT chỉ ghi khi có bóc. Doc comment `DictEntryEditPhoneticButtons.AffixSource`, `LocalNameFilterPhonetic`, `ReaderAINameReviewSheet+Edit` và rules `name-filter.md` / `ui-conventions.md` cập nhật theo.
- Chưa build được (Windows), chưa thử trên máy.

## [1.3.1244] - 2026-12-05

### chore: ghi chú rules theo hàng nghĩa viết liền và cụm nút dịch QT · Nhật · Anh · tiện ích (1.3.1242–1243)

- Áp ghi chú bàn giao của session panel Dịch (session con không sửa được `.claude/`): `ui-conventions.md` thêm mục "Hàng nghĩa viết liền + cụm nút dịch" (`TranslatedTokenLine`, dải tô liền vùng rule, `MeaningTranslateButtonRow`), sửa câu thẻ Rule (dòng nghĩa trên, nút ⊕) và câu nút Nhật / Anh (cụm riêng icon 名, có ở mọi màn Sửa từ kể cả chế độ danh sách).
- `translation.md` đoạn bộ dịch tiện ích: nút EN / VI ở ô nghĩa (dịch đúng phần chọn, mã ngôn ngữ ở `MeaningTranslateEngineSupport`) và nút QT (`translateTerm` theo truyện / `scopeBookId`).
- `name-filter.md`: hai nút Nhật / Anh của màn Sửa từ nay là cụm trong cụm nút dịch, hành vi giữ.
- Chỉ tài liệu, không đổi code.

## [1.3.1243] - 2026-12-05

### feat: nút đoán Nhật · Anh thành cụm riêng icon 名 sau QT, có ở panel Dịch và mọi màn Sửa từ

- Anh Bửu (sau 1.3.1242): "Anh chọn kiểu Nhật · Anh nào: tôi chọn B", "Cho tất cả (kể cả màn dịch) đều có đoán nhật anh luôn. Mấy màn khác không có tiền tố hậu tố thì đoán cả cụm được chọn" — kiểu B ở mockup https://claude.ai/artifact/24mDqWGaNdV3azNwJ2DYFX.
- [Nhật][Anh] thôi dính vào QT (kiểu A dùng chung icon app): thành **cụm riêng** ngay sau [QT], cách 2 pt, icon ô 名 nền xám đậm viền vàng (`MeaningTranslateButton.Icon.phonetic`, chữ hạ sát đáy để badge góc không đè), badge vàng "Nhật" / "Anh" như cũ.
- Cụm có ở **mọi** chỗ dùng `MeaningTranslateButtonRow` (bỏ tham số `showsPhonetic`): panel Dịch (Reader + truyện tranh) và mọi màn Sửa từ có ô nghĩa, kể cả chế độ danh sách (Hậu tố, Tiền tố, Họ, token tùy chọn) — trước chỉ màn Sửa từ chế độ từ điển.
- Bóc tiền tố / hậu tố chỉ khi màn duyệt Lọc name local đặt `dictEntryPhoneticAffixes` (như 1.3.1187); nơi khác phiên **cả phần đang chọn**. Phần chọn không có chữ Hán ⇒ hai nút mờ. Kết quả điền ô nghĩa, lỗi mô hình phiên âm Anh ⇒ toast như cũ.
- `check_architecture.py`: vẫn chỉ violation cũ `JSDom.swift`. Chưa build (máy Windows), chưa thử trên máy.

## [1.3.1242] - 2026-12-05

### feat: hàng nghĩa viết liền một câu, dải tô liền cho phần chọn và vùng rule, cụm nút dịch QT · Nhật · Anh · tiện ích ở ô nghĩa panel Dịch và màn Sửa từ

- Anh Bửu: "hàng nghĩa của phần dịch, đừng tách riêng các token rời ra như vậy, hãy hiển thị như câu bình thường, 2 trở lên được chọn thì phần chọn liền các token luôn chứ đừng rời ra", rồi thêm nút dịch tiện ích ("mỗi hàng ext có 2 nút convert sang tiếng anh và tiếng việt. Phân biệt bằng badge ở góc nút", "Nhấn vào nút sẽ dịch và hiển thị ngay trên ô nhập nghĩa"), nút QT đầu cụm ở mọi màn, Nhật / Anh "sau QT"; duyệt mockup https://claude.ai/artifact/24mDqWGaNdV3azNwJ2DYFX.
- **Hàng nghĩa viết liền** (`TranslatedTokenLine` + bộ dựng thuần `TranslatedTokenLineFormatter`, `Views/Common/DefinitionPanel/`): token nối bằng một dấu cách, dấu câu Trung đổi như bản dịch (`，` → `,`) và dính chữ trước, dấu mở dính chữ sau; phần chọn là **một dải** màu nhấn 25 % góc vuông phủ cả dấu cách giữa các token, không in đậm; token nghĩa rỗng không chiếm chỗ, chọn mỗi nó ⇒ vạch dọc 4 pt. Vẫn một dòng cao 24, cuộn ngang, tự cuộn tới phần chọn; chạm chữ = chọn trọn token. Dùng chung panel Dịch (Reader + truyện tranh), panel Xoá từ rác (`SelectionSentenceCard`), mọi màn Sửa từ (`DictEntryEditSheet+Rows`, giữ gạch chân tiền tố / hậu tố của Lọc name).
- **Panel Dịch — thẻ câu gốc + thẻ Rule**: cụm của rule đang chọn tô một dải liền màu nhấn 25 % (trước: từng chữ ô xanh lá bo 3), sát mép chữ đầu / cuối, phủ khe 2 pt giữa các chữ trong cụm; thẻ Rule đổi chỗ hai hàng (dòng nghĩa rule trên, "Rule" + chip dưới); nút "+ Rule" thành icon ⊕ (vòng 26, vùng chạm 32 × 30).
- **Cụm nút dịch** (`MeaningTranslateButtonRow`, `MeaningTranslateButton`, `MeaningTranslateEngineSupport`) ở hàng aa…AA, trước ⚙, cuộn ngang: [QT] icon app (`translateTerm` của phần chọn, như nghĩa gợi ý — panel theo truyện, màn Sửa từ theo `scopeBookId`) · [Nhật][Anh] dính sau QT ở 4 màn Sửa từ chế độ từ điển (VP / Name / Pronouns, duyệt AI, Lọc name — kiểu A) · mỗi tiện ích loại `translate` đã cài một cặp [EN][VI] (icon tiện ích, badge xám / trắng). Có ở panel Dịch và mọi màn Sửa từ có ô nghĩa, kể cả chế độ danh sách (Hậu tố, Tiền tố, Họ, token tùy chọn — không có Nhật / Anh). Tiện ích dịch từ tiếng Trung theo mã nó khai (`zh*`, không có thì Tự nhận), không khai đích EN / VI ⇒ nút mờ; đọc danh sách lỗi hoặc không khai ⇒ đoán zh → en / vi; model / kiểu dịch theo cấu hình tiện ích; mỗi lần bấm gọi script (`bypassCache`). Đang chạy: viền màu nhấn ở nút, nút khác chờ, vòng xoay thay nút xoá, chữ cũ mờ 0,45; lỗi ⇒ toast + log `❌ [MeaningTranslate]`, ô nghĩa giữ; đổi phần chọn / rời màn ⇒ bỏ kết quả.
- `DictEntryEditPhoneticButtons` thôi là view: còn `AffixSource` + khoá môi trường `dictEntryPhoneticAffixes` (giữ nguyên tên để duyệt name AI / Lọc name không phải sửa) và hàm `transliterate`; log `🔤 [DictEdit]`, toast lỗi mô hình phiên âm Anh như cũ.
- `check_architecture.py`: vẫn chỉ violation cũ `JSDom.swift`. Chưa build (máy Windows), chưa thử trên máy.

## [1.3.1241] - 2026-12-05

### feat: màn duyệt name so nghĩa với Name / VP đang áp dụng — badge KHÁC, chọn sẵn từ mới và khác nghĩa, menu Chọn theo nhóm, sắp từ mới → khác nghĩa → còn lại

- Anh Bửu: "Ở danh sách name của lọc name và AI hãy thêm so sánh nghĩa của kết quả thu được với của vp/name cao nhất đang áp dụng. Nếu có khác nhau hãy chọn luôn. Thêm option chọn/bỏ chọn nghĩa khác, từ mới, tất cả" — mockup https://claude.ai/artifact/1Wa6YRT7dqDbyJroLRHQw3. Áp cả luồng Lọc name local lẫn AI (chung thẻ `ReaderAINameReviewCardView`).
- `AIBookDataInspector.decorateExtractedNames` ghi thêm `AIExtractedName.appliedMeaning` = vế đầu nghĩa ở lớp cao nhất có name: Name riêng › Name Chung › Name gốc › VP riêng › VP Chung › VP gốc (`nameMeaning` / `vietPhraseMeaning` thay `checkWordInNames` / `checkWordInVietPhrase`). Trường mới tuỳ chọn trong JSON (gói tạm / tin cũ đọc được, thiếu ⇒ coi như trùng nghĩa).
- Luật so anh chốt (`AIExtractedName+MeaningComparison`): chỉ so vế đầu ("khi dịch chỉ dùng vế đầu tiên"), khác chữ hoa / thường không tính là khác, dấu thanh vẫn tính.
- Hàng khác nghĩa: badge **KHÁC** viền hồng, dòng nghĩa "<nghĩa mới> · đang: <nghĩa đang dùng>" cùng một dòng — hàng vẫn hai dòng cao cố định.
- Ô tích lúc vào màn duyệt (vừa lọc / quét xong, mở lại gói tạm, ↶ Hoàn tác hàng gạch): từ mới + khác nghĩa chọn sẵn, chỉ trùng nghĩa bỏ chọn (trước: mọi name đã có trong Name / VP đều bỏ chọn).
- Nút "Chọn hết / Bỏ chọn" ⇒ menu **"Chọn ⌄"** (`ReaderAINameReviewCardView+MeaningCompare`): nghĩa khác · từ mới · tất cả, mỗi nhóm "Chọn … (N)" / "Bỏ chọn …"; áp lên hàng đang hiện (ô tìm + chip), bỏ hàng gạch. Nút "?" cạnh "Tên riêng (N)" giải thích thứ tự ưu tiên và ba nhóm.
- Sắp mặc định cả hai luồng "Mới, khác nghĩa trước" (anh Bửu: "mặc định sắp xếp hãy cho từ mới trước từ khác nghĩa trước từ còn lại"; `SortMode.newThenDifferentFirst` thay `notInDictionaryFirst`, luồng AI trước đây "Đã chọn trước"); mỗi nhóm số lần giảm dần rồi chữ Hán. "Nhiều lần nhất" chỉ ở luồng local.
- Lưu giữ popup ghi đè như cũ (anh chọn "để popup như cũ"). Log `🔎 [LọcName] Màn duyệt` ghi thêm số name khác nghĩa. Ghi chú: `.claude/rules/name-filter.md` đoạn "So nghĩa với từ điển ở màn duyệt name".
- Chưa build (máy Windows), chưa thử trên máy.

## [1.3.1240] - 2026-12-05

### chore: ghi chú rules theo màn Giọng dự phòng kiểu thẻ (1.3.1238)

- Session con làm 1.3.1238 không sửa được `.claude/` ⇒ session chính áp ghi chú bàn giao của nó, theo cấu trúc rules mới của 1.3.1239.
- `tts.md`: gạch "Cài đặt TTS kiểu thẻ" — màn Giọng dự phòng nay cũng kiểu thẻ (Trình đọc dự phòng · Tốc độ · Phát âm · Nâng cao), mảnh dùng chung thêm `TTSReaderPronunciationRows` (chung hai màn ⇒ công tắc phát âm mới chỉ sửa một nơi) + `TTSReaderSettingsLinkRow`, `TTSNumericNormalizationRow` bỏ `showsIcon`; checklist thêm trình đọc offline bước (3) đổi sang nhánh trong `TTSReaderPronunciationRows`; đoạn "Phiên âm tiếng Nhật" bỏ câu lặp "màn Giọng dự phòng"; gạch "Giọng dự phòng khi TTS online lỗi" mô tả màn mới.
- `tts-vtts.md`: thanh Tự đọc nhanh tối đa và hàng từ điển vtts dùng chung hai màn (`VttsNativeSpeedRow`, `VttsReaderManagementRows` bỏ ở 1.3.1238).
- `tts-vieneu.md`: hàng tên Nhật / Đọc chậm đoạn có tên nằm ở `TTSReaderPronunciationRows` chung hai màn (trước phải thêm cả hai nơi). Chỉ tài liệu, không đổi code.

## [1.3.1239] - 2026-12-05

### docs: tách ghi chú vtts sang tts-vtts.md và bộ lọc name sang name-filter-engine.md (/doctor)

- Anh Bửu chạy `/doctor` (session "Doctor command") sửa tài liệu: `tts.md` và `name-filter.md` vượt 40k ký tự ⇒ tách.
- `.claude/rules/tts-vtts.md` (mới, `paths` theo file vtts + `Vendor/vtts/**`): nguyên đoạn "vtts Việt–Anh" chuyển từ `tts.md`. Đầu `tts.md` liệt kê mọi chỗ còn nhánh vtts (`localPlaybackRate`, `loadParamsForCurrentTool`, `persist*`, `resetPrefetchSettings`, `TTSManager+LiveSpeed`, fingerprint `TTSSettingsSnapshot`, `PhoneticDictionaryWriter.Destination`, `TTSOnlineFallbackSettings.Engine.vtts`, `BackupPaths.ttsDictionaryFiles`) để sửa chỗ đó thì đọc file mới.
- `.claude/rules/name-filter-engine.md` (mới, `paths` bộ lọc + `Views/Reader/NameFilter/CharSets/**` + `Tools/lac-export/**`): Bộ chữ của luật, LAC + bộ luật, luật rác, nghĩa, tên Latin / Nhật, tách tên. `name-filter.md` còn danh sách, luồng Reader, màn duyệt, gói tạm, lịch sử lọc (`paths` thêm `ReaderAINameReview*`, bỏ `Tools/lac-export/**`); `translation.md` trỏ tới cả hai file.
- Gạch "Cài đặt TTS kiểu thẻ" chuyển từ `ui-conventions.md` sang `tts.md`; `ui-conventions.md` bỏ câu cũ về "Sửa mục" của `BaseDictionaryListView`.
- `AGENTS.md`: bảng "Ghi chú theo phân hệ" thêm `tts-vtts.md`, `name-filter-engine.md`. Chỉ tài liệu, không đổi code.

## [1.3.1238] - 2026-12-05

### feat: màn Giọng dự phòng kiểu thẻ như Cài đặt TTS — Trình đọc dự phòng, Tốc độ, Phát âm, Nâng cao; hàng phát âm dùng chung hai màn

- Anh Bửu 2026-12-05: "bạn sót chưa chuẩn hóa cài đặt cho giọng dư phòng của tts online". Màn `TTSFallbackVoiceSettingsView` bỏ bố cục cũ (header "Quản lý riêng của trình đọc" / "Đọc số" / "Cấu hình giọng nói", Stepper + Slider, nút chữ "Đặt lại", Picker trơn) ⇒ bốn thẻ theo khuôn Cài đặt TTS 1.3.1234, giải thích chỉ sau nút "?":
  1. **Trình đọc dự phòng**: menu "Trình đọc" (`TTSSettingsMenuRow`, icon phao cứu sinh như hàng "Giọng dự phòng" dẫn vào; menu nhãn đầy đủ Không dùng / NghiTTS (Piper Offline) / VieNeu-TTS v3 (Offline) / vtts Việt–Anh (Offline), cuối hàng tên ngắn) rồi hàng giọng đọc — menu đứng trước để chọn engine từ "Không dùng" không đẩy menu xuống.
  2. **Tốc độ**: thanh "Tốc độ nghe" (`TTSSettingsSliderRow`, `TTSSpeedPolicy.playbackRange` bước 0,1, vẫn ghi qua `TTSOnlineFallbackSettings.setPlaybackSpeed`), Nano thêm "Tốc độ tổng hợp", vtts thêm "Tự đọc nhanh tối đa"; ↺ ở tiêu đề thay nút "Đặt lại" (hàm `reset` giữ nguyên).
  3. **Phát âm**: hàng riêng của trình đọc + "Chuẩn hóa cách đọc số". vtts: hàng "Từ điển phiên âm vtts · Bật ›" (công tắc Áp dụng ở đầu trang từ điển) thay hai hàng cũ; VieNeu: Đọc chậm đoạn có tên dạng menu, từ điển tiếng Nhật một hàng cao cố định; NghiTTS: từ điển phiên âm cá nhân, "Tiền xử lý & ngắt nghỉ", Phiên âm tiếng Nhật.
  4. **Nâng cao**: Cài đặt VieNeu TTS (vẫn `selectsForFallback: true`) / Cài đặt NghiTTS; vtts không có lối vào nào nên không có thẻ.
- Dùng chung thay vì chép (thêm công tắc lần sau chỉ sửa một nơi): `TTSReaderPronunciationRows` (mới, `Views/Settings/TTS/SettingsCard/` — các hàng phát âm riêng của mọi trình đọc + `helpParagraphs(forTool:)`, thay `readerPronunciationRows` / `vieNeuPronunciationRows` của Cài đặt TTS) và `TTSReaderSettingsLinkRow` (mới — lối vào Cài đặt VieNeu TTS / NghiTTS của mục Nâng cao); `VieNeuSynthesisSpeedRow` đổi sang thanh kiểu thẻ, Cài đặt TTS dùng lại (truyền `onSaved` bỏ đệm, màn dự phòng không truyền như cũ); `VttsNativeSpeedSliderRow` dùng cho cả hai màn.
- Bỏ `VieNeuReaderManagementRows`, `VttsReaderManagementRows`, `VttsNativeSpeedRow` (không còn nơi gọi; câu giải thích chuyển sang `TTSReaderSettingsLinkRow.vieNeuEngineConfigHelp`, `TTSReaderPronunciationRows.vttsDictionaryHelp`, `VttsNativeSpeedSliderRow.helpParagraphs` / `decimal`; giải thích Tốc độ của VieNeu sang `VieNeuSynthesisSpeedRow.helpParagraphs`). `TTSNumericNormalizationRow` bỏ tham số `showsIcon` (mọi nơi gọi đều dùng icon); `TTSJapaneseTransliterationRow` giữ (Cấu hình NghiTTS còn nhãn chữ trơn). Chú thích các file liên quan ghi lại theo chỗ mới.
- Giữ như cũ, không có ở màn dự phòng: bộ đệm / tải trước, Cao độ, Đọc lai, Thay thế ký tự, Ngắt cụm số; dòng "Turbo theo kịp tới…" dưới thanh Tốc độ (Cài đặt TTS có) cũng không thêm. Không đổi khoá `@AppStorage` / logic.
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`. CHANGELOG 31 entry ⇒ đẩy 1.3.1208 sang `CHANGELOG.archive.md`.

## [1.3.1237] - 2026-12-05

### docs: sửa chú thích cũ "lưu xong mới xoá gói" của Lọc name local

- `LocalNameFilterSession+Drafts.swift` (doc đầu file) và `LocalNameFilterSession.swift` › `savePending` còn ghi "lưu xong mới xoá gói" — từ 1.3.1176 `LocalNameFilterSheet.save` lưu xong **ghi đè** gói (gói rỗng thì xoá), lưu lỗi thì ghi lại ⇒ ghi lại đúng.
- Lượt `/doctor` 2026-12-05 tìm ra. Chỉ chú thích, không đổi code chạy. CHANGELOG 31 entry ⇒ đẩy 1.3.1207 sang `CHANGELOG.archive.md`.

## [1.3.1236] - 2026-12-05

### docs: sửa chú thích cũ của resetPrefetchSettings theo Cài đặt TTS kiểu thẻ

- `TTSManager+VieNeu.swift` › `resetPrefetchSettings()`: doc còn ghi tên mục cũ "Tải trước dữ liệu" và lý do "`TTSSettingsView` ở trần 519 dòng" (file nay 147 dòng sau 1.3.1234) ⇒ ghi lại đúng hai lối gọi hiện có: ↺ ở tiêu đề mục "Nâng cao" (bộ đệm một thiết lập, `TTSSettingsView+Advanced`) và ↺ ở header trang "Bộ đệm & tải trước" (`TTSBufferSettingsView`); giữ lý do gom về service (chuỗi cũ thiếu nhánh `vieneu` ⇒ đặt lại nhầm engine).
- Cùng hàm: chú thích nhánh `vieneu` ghi mặc định "200 ký tự, ngưỡng `NghiSynthesisPolicy.defaultSafeCachedTimeThreshold`" sai với code (`applyVieNeuParamsIfNeeded` và chính nhánh đó dùng 100 ký tự, `VieNeuSynthesisPolicy.bufferedSecondsTarget`) ⇒ sửa cho khớp.
- Chỉ chú thích, không đổi code chạy. CHANGELOG 31 entry ⇒ đẩy 1.3.1206 sang `CHANGELOG.archive.md`.

## [1.3.1235] - 2026-12-05

### chore: ghi chú rules theo Cài đặt TTS kiểu thẻ, nút Tốc độ của sheet nghe và lệnh về chương đang đọc

- Hai session con (1.3.1232 nút Tốc độ, 1.3.1234 Cài đặt TTS kiểu thẻ) không sửa được `.claude/` ⇒ session chính áp ghi chú bàn giao của chúng.
- `ui-conventions.md`: gạch mới "Cài đặt TTS kiểu thẻ" (thứ tự thẻ, mảnh dùng chung ở `Views/Settings/TTS/SettingsCard/`, luật bộ đệm một / từ hai thiết lập, cao độ chỉ Siri, hàng "… · Bật ›" của từ điển phiên âm, màn Giọng dự phòng opt-in `showsIcon`).
- `tts.md`: tên mục mới ("Khi giọng online lỗi", "Phát âm", "Nâng cao", thanh "Tự đọc nhanh tối đa"); sửa câu sai với code "`isExtensionTool` cũng đúng với vtts" (`TTSManager.isExtensionTool` loại `vtts`); tốc độ vtts đổi được ở popup Tốc độ phát (`TTSManager+LiveSpeed`).
- `tts-vieneu.md`: hàng Tên riêng kiểu Nhật / Đọc chậm đoạn có tên / Đọc lai theo chỗ mới ở Cài đặt TTS (thêm công tắc VieNeu mới ⇒ thêm cả màn Giọng dự phòng).
- `floating-pills.md`: hàng nút Mục lục · Giọng đọc · Tốc độ · Dừng + popup Tốc độ phát (1.3.1232); về chương đang đọc khi Reader bị màn toàn màn của nó / Chi tiết che ⇒ gỡ màn rồi mới nhảy (1.3.1231 / 1.3.1233).
- CHANGELOG 31 entry ⇒ đẩy 1.3.1205 sang `CHANGELOG.archive.md`. Chỉ tài liệu, không đổi code.

## [1.3.1234] - 2026-12-05

### feat: Cài đặt TTS kiểu thẻ theo mockup — mục Tốc độ, Phát âm, Nâng cao; giải thích sau nút ?, bộ đệm ở trang con

- Anh Bửu 2026-12-05 duyệt mockup https://claude.ai/artifact/SLcxm7nvLcm8XQ5JktKdzX ("mockup Ok"): làm lại giao diện màn Cài đặt TTS, **chỉ đổi cách trình bày** — mọi cài đặt còn lối vào, không đổi khoá `@AppStorage` / logic.
- **Bố cục** (`TTSSettingsView` + `+Reader` / `+Speed` / `+Pronunciation` / `+Advanced` mới): `Form` nhóm thẻ, tiêu đề mục chữ hoa, giải thích chỉ sau nút "?" (bỏ các chú thích dưới hàng: ngưỡng đệm, ngắt số, cao độ), hàng cao cố định. Mảnh dùng chung ở `Views/Settings/TTS/SettingsCard/` (ô icon, tiêu đề mục có "?" + ↺, hàng thanh trượt − / thanh / +, hàng stepper, hàng menu chữ ngắn, hàng từ điển "… · Bật ›").
- **Thẻ đầu**: hàng giọng đọc (vòng 44, tên đậm — màn Giọng dự phòng dùng chung nên đổi theo) + "Trình đọc" (menu giữ nhãn và thứ tự Picker cũ, cuối hàng tên ngắn "VieNeu-TTS v3 · Offline"…).
- **Tốc độ** (thay "Cấu hình giọng nói"): "Tốc độ nghe"; Nano thêm "Tốc độ tổng hợp" với dòng "Nghe thực tế X×" luôn có mặt (cam khi > 2,0×); vtts "Tự đọc nhanh tối đa" (`VttsNativeSpeedSliderRow`, dòng "vtts đọc X× · trình phát kéo thêm Y×"); Turbo: dòng "Turbo theo kịp tới khoảng 2,0×" luôn có mặt, vượt mức đổi thành cảnh báo cam tại chỗ; **Cao độ chỉ Siri** (engine offline / TTS tiện ích không chỉnh được — trước hiện mờ). ↺ = "Đặt lại" cũ. Dải, bước lấy từ `TTSSpeedPolicy`, `VieNeuSynthesisPolicy`, `VttsTTSService`.
- **Đọc lai Nano · Turbo**: công tắc có ô icon, trạng thái cặp giọng là **một** hàng cao cố định, nút chữ cuối hàng "Bỏ qua" · "Tải" (thiếu file) / "Thử lại" (lỗi) / vòng xoay nhỏ (đang tạo — thay thanh tiến độ), không chèn hàng.
- **Khi giọng online lỗi** gộp mục "TTS online" cũ: Giọng dự phòng ›, "Số lần thử lại" (khoá ở 1 khi có giọng dự phòng), "Chờ mỗi lượt" (= Timeout mỗi lượt thử). `TTSOnlineSynthesisSection` bỏ.
- **Phát âm** (gộp phần phát âm của "Quản lý riêng của trình đọc", "Quản lý thay thế ký tự", "Tiền Xử Lý Số Rời Rạc"): VieNeu — công tắc từ điển phiên âm, "Phiên âm tiếng Nhật", "Đọc chậm đoạn có tên" (menu), "Từ điển tiếng Nhật" một hàng ("Đã tải ›" / "Chưa tải · Tải"); NghiTTS — Từ điển phiên âm cá nhân, Tiền xử lý & ngắt nghỉ, "Phiên âm tiếng Nhật"; vtts / Siri / TTS tiện ích — hàng gộp "Từ điển phiên âm … · Bật ›", công tắc **Áp dụng** dời vào đầu trang từ điển (`VttsPhoneticDictionaryView` / `TTSToolPhoneticDictionaryView` `showsApplyToggle`; màn Giọng dự phòng và từ điển chung giữ công tắc ở hàng). Sau đó "Thay thế ký tự", "Chuẩn hoá cách đọc số" (trình đọc offline), "Ngắt cụm số" (`TTSNumberSeparatorMenuRow` — menu nhãn đủ, cuối hàng chữ ngắn; lưu qua `@AppStorage` cùng khoá nên chọn xong hàng vẽ lại ngay).
- **Nâng cao**: Cài đặt VieNeu TTS / Cài đặt NghiTTS / Cấu hình tiện ích; bộ đệm ("Tải trước dữ liệu" cũ) — trình đọc **một** thiết lập (Siri, vtts, tiện ích tự khai đủ) ⇒ stepper ngay trong mục + ↺ ở tiêu đề; **từ hai** ⇒ "Bộ đệm & tải trước ›" sang trang con `TTSBufferSettingsView` (↺ ở header). Khoá, dải, bước, nhánh theo trình đọc giữ nguyên (`TTSBufferSettingRows.kinds`).
- Hàng dùng chung với màn Giọng dự phòng / Cấu hình NghiTTS đổi kiểu **opt-in** (`showsIcon`), các màn đó giữ bố cục cũ. Chữ hướng dẫn "Cài đặt TTS → Quản lý riêng của trình đọc" ở màn Từ điển tiếng Nhật và Cài đặt VieNeu TTS đổi thành "→ Phát âm". Bỏ `TTSSettingsView+Voice`, `+Vtts`, `+NumberPreprocessing`.
- **Lệch mockup**: TTS tiện ích vẫn có hàng "Từ điển phiên âm" (mockup Online không vẽ, nhưng code có từ điển riêng); "Nâng cao" có ↺ khi bộ đệm nằm thẳng trong mục (giữ "Đặt lại"); mục Phát âm của TTS tiện ích có nút "?"; chữ giải thích lấy từ code; nhãn "Đọc chậm đoạn có tên" bỏ "(Nano)" như mockup (giải thích vẫn ghi); chữ cảnh báo Turbo rút còn một dòng; "Chuẩn hóa" giữ chính tả của code.
- Ghi chú `.claude/rules` (`tts.md`, `tts-vieneu.md`, `ui-conventions.md`) **chưa** cập nhật: hook không cho session con sửa `.claude/` — nội dung cần sửa đã chuyển cho session chính.
- CHANGELOG 31 entry ⇒ đẩy 1.3.1204 sang `CHANGELOG.archive.md`.
- `check_architecture.py`: chỉ còn violation cũ của `JSDom.swift`. Chưa build trên macOS (máy Windows), chưa thử trên máy.

## [1.3.1233] - 2026-12-05

### fix: về chương đang đọc từ sheet nghe cũng đóng màn Lọc name local

- Anh Bửu 2026-12-05: "Đóng luôn Lọc name local đi" (1.3.1231 cố ý để màn này đứng yên vì có thể đang duyệt dở).
- `ReaderView.handlePlayingChapterJumpRequest`: Lọc name local đang che Reader ⇒ gỡ như Từ điển truyện / Tìm trong chương, cú nhảy chạy ở `onDismiss` của cover (`ReaderView+LocalNameFilter`).
- `LocalNameFilterSheet` tự đóng theo `openCurrentlyPlayingReader` / `navigateReaderToPlayingChapter` như ⌄: đang duyệt chưa Lưu ⇒ giữ gói tạm + toast "Đã giữ gói tạm (N name)", lượt lọc đang chạy bị huỷ (ghi Lịch sử lọc "Đã huỷ"). Log `🧩 [LọcName] Về chương đang đọc ⇒ đóng màn Lọc name local`.
- CHANGELOG 31 entry ⇒ đẩy 1.3.1203 sang `CHANGELOG.archive.md`.
- `check_architecture.py`: chỉ còn violation cũ của `JSDom.swift`. Chưa build trên macOS (máy Windows), chưa thử trên máy.

## [1.3.1232] - 2026-12-05

### feat: sheet nghe TTS thêm nút Tốc độ mở popup chỉnh tốc độ phát; hàng nút đổi kiểu icon tròn trên, chữ nhỏ dưới

- Anh Bửu 2026-12-05: "thêm 1 nút tốc độ, bấm vào hiển thị popup điều chỉnh tốc độ phát / nút tốc độ nằm cùng hàng mục lục/giọng đọc/dừng / đổi cách hiển thị các nút này kiểu icon to phía trên, chữ nhỏ phía dưới căn đều vừa đủ icon"; duyệt mockup ("Duyệt").
- **Hàng dưới sheet nghe** (`TTSQuickControlSheet.actionRow`): Mục lục · Giọng đọc · **Tốc độ** · Dừng — bốn cột đều, mỗi nút là icon trong vòng tròn 50 + nhãn 11 bên dưới (`actionButton`); Dừng giữ màu đỏ. Nút Tốc độ hiện số đang dùng ("1,2×") thay icon — `TTSWidgetSnapshot.speed` mới, `TTSWidgetStateReader` nghe thêm `TTSManager.$speed`.
- **Popup Tốc độ phát giữa màn** (`TTSSpeedPopup` + `.ttsSpeedPopup(isPresented:)` ở `TTSSpeedPopupModifier`, khuôn popup Hẹn giờ 1.3.1226; gắn ở gốc sheet nghe): số lớn với nút − / + bước 0,1, thanh kéo theo `TTSSpeedPolicy.playbackRange` (0,5–5,0×), "Mức nhanh" 0,8 / 1,0 / 1,2 / 1,5 / 2,0 / 3,0×, nút "Về 1,0×", giải thích sau nút "?". Chạm ngoài thẻ ⇒ đóng.
- **Đổi ngay khi đang nghe, không tạm dừng**: popup ghi thẳng `TTSManager.speed` (cùng biến với thanh Tốc độ ở Cài đặt TTS, lưu theo trình đọc như cũ) ⇒ VieNeu / NghiTTS / vtts / TTS tiện ích đổi tốc độ phát ở đoạn đang phát, Siri từ đoạn kế. Không đi đường tạm dừng + dựng lại đoạn của Cài đặt TTS.
- **vtts tự đọc nhanh** (`TTSManager+LiveSpeed.liveSpeedChangeDidFinish(from:)`, gọi một lần khi popup đóng): trình đọc là vtts và tốc độ tự đọc đổi (chỉ khi "vtts tự đọc nhanh tối đa" > 1,0) ⇒ bỏ tiếng đã đệm sau đoạn đang phát qua `discardVieNeuAudioAfterCurrent` (nay `internal`, cùng đường bỏ đệm khi đổi tốc độ tổng hợp VieNeu). Giới hạn: lúc popup còn mở, vài đoạn vtts đã đệm vẫn mang tốc độ tự đọc cũ. Log `[TTSRoute] popup toc do: …` (cần bật log).
- Ghi chú `.claude/rules/tts.md` (đoạn vtts "Tốc độ chỉ đổi ở sheet Cài đặt TTS…") và `floating-pills.md` (hàng nút sheet nghe) **chưa** cập nhật: hook không cho session con sửa `.claude/` — nội dung cần thêm đã chuyển cho session chính.
- CHANGELOG 31 entry ⇒ đẩy 1.3.1202 sang `CHANGELOG.archive.md`.
- `check_architecture.py`: chỉ còn violation cũ của `JSDom.swift`. Chưa build trên macOS (máy Windows), chưa thử trên máy.

## [1.3.1231] - 2026-12-05

### fix: về chương đang đọc từ sheet nghe khi đang ở Từ điển truyện / danh sách con — đóng màn che rồi Reader mới nhảy

- Anh Bửu 2026-12-05: "bấm vào nhảy tới chương đang đọc không hoạt động khi ở từ điển và các danh sách khác thuộc từ điển".
- Nguyên nhân: Từ điển truyện mở từ Reader là `fullScreenCover` (1.3.1188), danh sách VP / Name / rule… đẩy tiếp bên trong. Chạm bìa / câu đang đọc ở sheet nghe gửi `navigateReaderToPlayingChapter` ⇒ Reader nhảy ở **bên dưới**, màn Từ điển vẫn che nên trông như không có gì xảy ra. Chỉ màn AI toàn màn tự đóng theo lệnh này.
- `ReaderView.handlePlayingChapterJumpRequest` (`ReaderView+Controls`): Reader đang bị che bởi Từ điển truyện, Tìm trong chương (toàn màn, 1.3.1192) hoặc Chi tiết đẩy vào từ bìa mục lục (Từ điển mở từ Chi tiết đẩy tiếp trên đó) ⇒ gỡ màn đó, giữ cú nhảy trong `pendingPlayingChapterJump` và chạy khi Reader hiện lại (`onDismiss` của cover / `onAppear`) — nhảy lúc đang bị che thì cuộn tới đoạn có thể bị bỏ lượt. Không bị che ⇒ nhảy ngay như cũ. Lọc name local **không** gỡ (có thể đang duyệt dở).
- `DictionaryHubView` (trình bày riêng: Reader, truyện tranh, phim) tự đóng theo `openCurrentlyPlayingReader` / `navigateReaderToPlayingChapter` như `ReaderAIFullScreenView` — phủ cả đường Reader bị coi là đã đóng (lệnh đi qua Kệ mở lại Reader). Đóng hai lần vô hại.
- Log `📖 [Reader] Về chương đang đọc (N) ⇒ đóng … trước, nhảy khi Reader hiện lại`, `📖 [Dictionary] Về chương đang đọc ⇒ đóng màn Từ điển` (cần bật log).
- CHANGELOG 31 entry ⇒ đẩy 1.3.1201 sang `CHANGELOG.archive.md`.
- `check_architecture.py`: chỉ còn violation cũ của `JSDom.swift`. Chưa build trên macOS (máy Windows), chưa thử trên máy.

## [1.3.1230] - 2026-12-05

### feat: icon Thêm vào kệ thành sách + / sách ✓ (Lucide) ở mọi chỗ — thay dấu ⊕, bookmark và ♡

- Anh Bửu 2026-12-05: "đổi icon thêm vào kệ khác đi", xem trang icon thật (SF Symbols vẽ trên máy macOS của CI + Lucide / Material / Tabler) rồi chọn "Dùng Sách + / sách ✓".
- Asset mới `LucideBookPlus` / `LucideBookCheck` (lucide-static v0.400.0, stroke `#000000`, template như `LucideCopy`), case `AppGlyph.bookPlus` / `.bookCheck` (nhãn VoiceOver "Thêm vào kệ" / "Đã ở kệ"); `Docs/ThirdParty/Lucide-LICENSE.txt` ghi thêm hai file.
- Sáu chỗ đổi icon (sách + khi chưa ở kệ, sách ✓ khi đã ở kệ):
  - Viên nút "Thêm vào kệ / Trên kệ" màn xem phim (`VideoWatchActionRow`, `pill` nhận thêm `glyph:`), giữ màu nhấn khi đang ở kệ.
  - Menu ⋮ "Thêm vào kệ" của item âm thanh / phim (`PlaylistListItemMenu`) và của phim đề xuất (`VideoWatchSuggestCard`): `Label(_:image:)`.
  - Sheet "+" của Chi tiết (`BookDetailFloatingActions`): `HubStyleActionSheetContent.Item` có thêm `glyph:` (khi có thì thay `systemImage`), giữ xanh lá cho "Đã ở kệ".
  - Nút góc sheet tuỳ chọn truyện (`BookActionSheet`) và nút kệ ở header mục lục Reader / truyện tranh (`ShelfToggleFlowModifier.glyph(isOnShelf:)`, thay `iconName`). Trước là `bookmark.fill` / `bookmark.slash.fill` **đỏ** — icon giờ chỉ trạng thái nên đang ở kệ tô **xanh lá** như Chi tiết (sách ✓ đỏ trông như báo lỗi). Mục lục Reader hết cảnh nút kệ trùng icon `bookmark.fill` với dấu trang.
  - Trang đĩa của màn nghe (`AudioDiscPage`): ♡ / ♥ ⇒ sách + / sách ✓, giữ màu nhấn khi đang ở kệ.
- Cỡ: icon Lucide vẽ ≈ 1,18 × cỡ SF cũ như `HeaderMetrics.assetIconSize` (17 → 20, 15 → 18, 14 → 16, 22 → 26), khung chạm giữ nguyên.
- Tài liệu: doc `AppGlyph`, `ShelfToggleFlowModifier`, `BookActionSheet`, `AudioDiscPage`, `AudioShelfToggle`; `.claude/rules/ui-conventions.md` thêm luật icon kệ, sửa "? · ✎ · 🔖".
- CHANGELOG 31 entry ⇒ đẩy 1.3.1200 sang `CHANGELOG.archive.md`.
- `check_architecture.py`: chỉ còn violation cũ của `JSDom.swift`. Chưa build trên macOS (máy Windows), chưa thử trên máy.

## [1.3.1229] - 2026-12-05

### chore: rút gọn ghi chú .claude/rules và AGENTS.md — bỏ chi tiết chép lại từ code, trỏ sang doc comment / grep

- Anh Bửu 2026-12-05: "commit luôn mấy file rules đang sửa dở đi" — commit nguyên phần sửa sẵn có trong cây làm việc (sửa lúc 17:30–17:34, không qua session này).
- Danh sách thuộc tính, khoá `UserDefaults`, danh sách chỗ dùng chép lại từ code thay bằng chỗ trỏ: doc comment `OfflineTTSTextPipeline`, `PremeasuredSheetController`, `FittedSheetModifier`, `DictEntryEditScopeToggle`, `LocalNameFilterPhonetic`, `LocalNameFilterMeaningComposer`, `AppReleaseNotesLoader`, đầu `Scripts/ci/vtts_bridge_smoke.c`; grep `.premeasuredSheet(` / `.glassPremeasuredSheet(` / `fallbackHeight:`; `MainTabView.announceExtensionUpdatesOnLaunch`.
- `tts.md` bỏ bảng 3 đường tổng hợp + câu cache `ChapterContentRepository` (còn ở `reader-text-pipeline.md`); "Mờ bìa NSFW" dời từ `AGENTS.md` sang `ui-conventions.md`; mục log và codegraph của `AGENTS.md` gọn lại.
- 13 file: `AGENTS.md` + `.claude/rules/` audio-playlist, ci-release, comic-video, extensions-js, floating-pills, name-filter, network-dns, storage, translation, tts-vieneu, tts, ui-conventions. Đã kiểm các chỗ trỏ tới có thật trong `Sources/` / `Scripts/ci/`. Không đổi code.

## [1.3.1228] - 2026-12-05

### chore: ghi chú rules theo sheet nghe TTS mới (popup Hẹn giờ, Mục lục 0,88, Cài đặt TTS toàn màn); đẩy CHANGELOG cũ sang archive

- Session sửa 1.3.1226–1227 không sửa được thư mục `.claude/` ⇒ session chính ghi hộ theo ghi chú của nó (đã đối chiếu tên type trong `Sources/`):
  - `ui-conventions.md` › "Sheet cao vừa nội dung": sheet Mục lục TTS (`TTSQuickChapterListSheet`, chỉ nấc 0,88, không đo) vào nhóm không đổi, kèm lý do lỗi cũ (đầu dò đo nhầm khung trang ngang ⇒ nhớ toàn màn ⇒ sheet nghe lùi, giật); bỏ "Hẹn giờ · mục lục TTS 710" khỏi danh sách số đo. "Màn toàn màn thay sheet": thêm Cài đặt TTS mở từ "Giọng đọc" của sheet nghe.
  - `floating-pills.md` › "Đĩa nghe": ⏱ ⇒ popup `TTSSleepTimerPopup`; Mục lục ⇒ `TTSQuickChapterListSheet` (thay tên cũ `TTSQuickTimerSheet`); "(sheet Hẹn giờ, hub…)" ⇒ "(sheet Mục lục TTS, hub…)".
  - `tts.md` › "Widget TTS chỉ một kiểu": `modelContainer` lấy từ `MediaDiscWindowManager` giờ chỉ còn cho màn Cài đặt TTS toàn màn.
- CHANGELOG 33 entry ⇒ đẩy 1.3.1196–1.3.1198 sang `CHANGELOG.archive.md`.
- Không đổi code. Các thay đổi chưa commit khác đang có trong `.claude/rules/` và `AGENTS.md` không thuộc commit này.

## [1.3.1227] - 2026-12-05

### fix: "Giọng đọc" của sheet nghe TTS mở Cài đặt TTS toàn màn như màn Trợ lý AI — sheet nghe không còn bị thu nhỏ, giật khi đóng

- Anh Bửu 2026-12-05: "cho giọng đọc hiển thị full màn, kiểu giống AI ấy" (duyệt bản diễn đạt, chọn tông "Tối như hiện giờ"). Nối tiếp 1.3.1226: Cài đặt TTS mở bằng `.sheet` (`NavigationStack`, nấc `.large`) chồng lên sheet nghe ⇒ iOS đẩy sheet nghe lùi ra sau (thu nhỏ), đóng thì giật — cùng lỗi Hẹn giờ · mục lục cũ.
- `TTSQuickControlSheet`: nút "Giọng đọc" ⇒ `fullScreenCover` (thay `.sheet` + `.appGlassSheet()`), gắn tường minh `.environment(\.colorScheme, .dark)` để giữ tông tối của sheet nghe. Đóng xong về lại sheet nghe đứng yên bên dưới.
- `TTSSettingsSheet` (vỏ, giữ tên cho khỏi đổi tên file): truyền `dismiss` của cover xuống `TTSSettingsView(onClose:)`; bỏ `.presentationDragIndicator` (cover không vuốt đóng được); nền đặc `systemGroupedBackground` phủ cả vùng an toàn (luật "Màn toàn màn thay sheet" — màn có sheet con); bỏ `@ObservedObject ttsManager` không dùng (vỏ thôi dựng lại theo mỗi thay đổi của `TTSManager`). Phiên tạm dừng vẫn khép ở `onDisappear` của vỏ.
- `TTSSettingsView`: thêm `onClose` (mặc định `nil`) ⇒ nút ⌄ `HeaderLeadingIconButton` trước tiêu đề "Cài đặt TTS" (`.pageTitle(_:style:leadingIcon:)`, như màn Trợ lý AI / Lọc name local); trang đẩy ở tab Cài đặt không truyền ⇒ không đổi.
- Comment cập nhật: `TTSQuickControlSheet`, `TTSSettingsPauseSession`. Ghi chú `.claude/rules/ui-conventions.md` (danh sách "Màn toàn màn thay sheet") cần thêm Cài đặt TTS — đề xuất ở ghi chú chung cho session chính.
- `check_architecture.py`: chỉ còn violation cũ của `JSDom.swift`. Chưa build trên macOS (máy Windows), chưa thử trên máy.

## [1.3.1226] - 2026-12-05

### fix: sheet nghe TTS không còn bị thu nhỏ khi mở Hẹn giờ / Mục lục — hẹn giờ thành popup giữa màn, Mục lục thành sheet riêng nấc cố định 0,88

- Anh Bửu 2026-12-05: "khi mở mục lục và hẹn giờ từ sheet nghe truyện mini, màn hình dưới luôn bị thu nhỏ lại, dẫn đến khi đóng sheet có độ giật nhất định"; rồi "tách hẳn màn hẹn giờ và màn mục lục ra", "hẹn giờ hiển thị kiểu popup đi", "thêm header để hiển thị thời gian còn lại và hủy. header nhỏ thôi" — duyệt mockup https://claude.ai/artifact/EybPZ7G447FMUWmHk5RXrM ("Ổn, làm luôn").
- Nguyên nhân (suy từ code, chưa có log máy): sheet Hẹn giờ · mục lục cũ dùng `.fittedSheet("Hẹn giờ · mục lục TTS", 710)`; `FittedScrollSheetProbe` lấy scroll view lớn nhất, không xét chiều cuộn ⇒ đo trúng khung trang ngang của `TabView(.page)` ⇒ số nhớ ≈ chiều cao sheet đang hiện + vùng vạch home (~34) ⇒ mỗi lần mở cao thêm tới toàn màn (kéo tay lên `.large` một lần cũng nhớ toàn màn). Sheet chồng lên sheet nghe mà ở nấc toàn màn ⇒ iOS đẩy sheet nghe lùi ra sau (thu nhỏ), đóng thì phóng lại ⇒ giật.
- ⏱ của sheet nghe mini ⇒ **popup giữa màn** `TTSSleepTimerPopup` + `.ttsSleepTimerPopup(isPresented:)` (`TTSSleepTimerPopupModifier`, khuôn `SaveChoicePopupModifier`: `fullScreenCover` nền trong, mở / đóng không hiệu ứng trượt, lớp tối 45%, thẻ kính bo 16 rộng tối đa 360, chạm ngoài thẻ ⇒ đóng; gắn ở gốc `body` của `TTSQuickControlSheet`). Header nhỏ cao 32: "Hẹn giờ tắt" + "Chưa hẹn" / "Còn m:ss" (đếm ngược) / "Dừng khi hết chương", có viên "Hủy" khi đang hẹn — chữ theo `timerMode`, không theo badge. Chọn mốc / "Hẹn giờ N phút" ⇒ hẹn rồi đóng; "Hủy" ⇒ huỷ hẹn giờ, popup vẫn mở. Màn thấp quá ⇒ thẻ cuộn (`ViewThatFits`).
- "Mục lục" ⇒ **sheet riêng** `TTSQuickChapterListSheet` (đổi tên từ `TTSQuickTimerSheet`): header bìa `TTSQuickChapterListHeader` (đổi tên từ `TTSQuickTimerHeader`, bỏ dải đồng hồ trên bìa + nút "Hủy", tự giữ reader bìa / tên ⇒ đếm ngược không dựng lại danh sách) → `ChapterTOCPanelHeader` ("Mục lục (N chương)" + ↓↑ + ô tìm luôn hiện, như mục lục Reader) → `TTSQuickChapterList` (đổi tên từ `TTSQuickTimerChapterList`; bỏ ô tìm ẩn + nút 🔍 nổi, nhận chữ tìm / thứ tự từ sheet, đảo thứ tự sau khi lọc, đổi thứ tự ⇒ cuộn lại tới chương đang phát; giữ nguyên `List` không `.id`, dịch tên trong hàng, lọc ngoài main sau 250 ms). Nấc **chỉ** `.fraction(0.88)` — không `.large`, không đo. Luồng chọn chương giữ nguyên (đóng sheet Mục lục xong mới báo `onOpenChapter`).
- Bỏ thanh tab con, hàng tên chương chạy chữ (`MarqueeText`) và nút ⚙ của sheet cũ ⇒ gỡ `TTSSettingsSheetHost` và cờ `TTSManager.showingSettingsSheet` (không còn ai bật; `TTSRootPresentationReader` bỏ trường + sink tương ứng). Cài đặt TTS vẫn mở bằng "Giọng đọc" của sheet nghe; phiên tạm dừng vẫn khép ở `TTSSettingsSheet.onDisappear`.
- `SleepTimerOptionsView` thêm `scrolls` (mặc định `true` ⇒ hẹn giờ phim / nhạc `MediaSleepTimerSheet` không đổi); popup truyền `false` (không `ScrollView`, không lề riêng).
- Comment cập nhật: `TTSQuickControlSheet`, `TTSChapterListReader`, `TTSSettingsPauseSession`, `TTSSettingsSheet`, `ReaderView.readerChapterListSheet`, `TTSManager.displayTitle(for:)`. Ghi chú `.claude/rules/` (ui-conventions, floating-pills, tts) cần sửa theo — session con không sửa được thư mục `.claude`, đề xuất ghi ở ghi chú chung cho session chính.
- File mới / đổi tên ⇒ chạy lại `xcodegen generate` khi build local (CI tự chạy). `check_architecture.py`: chỉ còn violation cũ của `JSDom.swift`. Chưa build trên macOS (máy Windows), chưa thử trên máy — việc "sheet 0,88 chồng lên sheet nghe không làm sheet nghe lùi" là hành vi iOS, chưa kiểm trên máy. "Giọng đọc" mở Cài đặt TTS (`NavigationStack`, nấc `.large`) vẫn có thể làm sheet nghe lùi — chưa sửa ở đây.

## [1.3.1225] - 2026-12-05

### chore: ScheduledAutoJobsRunner import Observation tường minh như các type @Observable khác; ghi chú playlist bỏ câu "màn xem phim không truyền rowSize"

- `ScheduledAutoJobsRunner.swift` thêm `import Observation` (quy ước của repo: mọi type `@Observable` import tường minh, không trông vào module khác kéo theo).
- `audio-playlist.md`: câu cũ "màn xem phim dùng chung hàng này, không truyền `rowSize`" đã sai từ 1.3.1223 ⇒ trỏ sang `comic-video.md`.
- Không đổi hành vi. Chưa build trên macOS (máy Windows) — kiểm bằng CI.

## [1.3.1224] - 2026-12-05

### fix: việc tự động theo lịch (sao lưu, dọn truyện lâu không đọc, dọn dung lượng, kiểm chương mới) kiểm lại khi quay lại app và mỗi 15 phút khi app đang mở

- Anh Bửu 2026-12-05: "vì sao mấy việc tự động khi đến giờ như sao lưu lại không tự chạy, chỉ khi tôi tắt mở lại máy chạy"; duyệt cách làm Javis trình lại ("Đúng, làm cả hai luôn").
- Nguyên nhân: ba việc chỉ nằm trong `.task` lúc `MainTabView` dựng lần đầu, còn kiểm chương mới chỉ chạy trong `.task` lúc Kệ hiện. App để chạy qua giờ hẹn (LiveContainer giữ app sống trong nền) thì không tới lượt cho tới khi tắt hẳn app rồi mở lại.
- `ScheduledAutoJobsRunner` mới (`Sources/Views/`, `@MainActor @Observable`) chạy một **lượt** (ba việc song song như trước, mỗi việc tự hỏi policy, chưa tới kỳ thì về ngay):
  - lúc mở app (một lần mỗi tiến trình);
  - mỗi lần **quay lại từ nền** — cờ đặt ở `.background`, dùng ở `.active`; kéo Trung tâm điều khiển hay màn chuyển app chỉ qua `.inactive` nên không tính;
  - mỗi **15 phút khi app đang hiện**; vào nền là dừng nhịp, không kiểm trong nền để khỏi tranh với TTS / phim.
- Lượt trước còn chạy ⇒ bỏ lượt mới.
- Việc nào hết nhịp hoãn (25 / 40 / 45 s) mà app đã vào nền ⇒ bỏ lượt, không đánh dấu kỳ. Chốt `isAppInForeground` nằm ở sao lưu / dọn truyện; dọn dung lượng dùng tham số mới `shouldProceed` của `StorageAutoCleanupCoordinator.runIfDue`. Việc đã bắt tay làm thì chạy xong.
- `runAutomaticBackupIfDue` / `runStaleBookCleanupIfDue` dời từ `MainTabView` sang `ScheduledAutoJobsRunner+Jobs`, giữ nguyên nội dung toast.
- Kệ kiểm chương mới lại khi `passToken` tăng (lượt quay lại app / theo nhịp), qua `ShelfView` `onChange` + Task rời. Cửa giãn cách / giờ chọn của `NewChapterCheckPolicy` vẫn áp; `autoCheck` đang chạy thì lượt chồng trả `nil`.
- Lời nhắc "Tự động sao lưu đang bật nhưng chưa cấu hình Telegram" (chỉ bật Telegram) giãn 24 giờ như lời nhắc Drive (`DriveAutoBackupPolicy.shouldWarnTelegramNotConfigured`). Không giãn thì sẽ thành toast lỗi mỗi lượt kiểm. Đường bấm tay vẫn báo ngay.
- Kèm theo (1.3.1223): danh sách xổ ở màn xem phim, khi chưa đo được khung, ước lượng theo bề ngang màn thật trừ lề, thay cho 343 pt cố định. Nhờ vậy máy rộng không lật từ "hiện hết" sang khung cuộn ở khung hình đầu.
- Giới hạn: app bị tắt hẳn thì không có gì chạy được (iOS).
- Tài liệu: `storage.md` có đoạn "Việc tự động theo lịch khi app đang mở"; `ui-conventions.md` trỏ khuôn toast sang `ScheduledAutoJobsRunner`.
- Kiểm tra:
  - `check_architecture.py` vẫn chỉ đỏ vi phạm cũ `JSDom.swift`.
  - Chưa build trên macOS (máy Windows), kiểm bằng CI.
  - Chưa thử trên máy. Kiểm bằng log `⏰ [AutoJobs]` (cần bật log).

## [1.3.1223] - 2026-12-05

### feat: danh sách playlist xổ dưới dải "Playlist" ở màn xem phim theo Kiểu hiển thị của loại Video

- Anh Bửu 2026-12-05: "hiển thị playlist trong trình phát dọc giống config kiểu hiển thị"; duyệt cách hiểu Javis trình lại ("Đúng, làm cả hai luôn").
- `VideoWatchPlaylistQueueList` đọc `BookListLayoutPreferences.layout(for: .video)` — cùng cài đặt với Kệ chip Video và trang chi tiết playlist phim; màn xem không có nút đổi kiểu. Danh sách: hàng `PlaylistItemRow` truyền "Cỡ dòng" (bìa ngang + chữ phóng theo nấc). Lưới / Chỉ bìa: `LazyVGrid` thẻ `PlaylistItemGridCard` bìa 16:9 theo số cột (đệm 8 trong khung), mục đang phát viền màu nhấn + vòng loa.
- Giữ: khung tối đa 310 pt cuộn bên trong, xổ ra / đổi mục thì cuộn tới mục đang phát, chạm ⇒ `jumpVideo(to:)`. Chọn hiện hết hay khung cuộn bằng **ước lượng** chiều cao (hàng Danh sách theo bìa / cỡ chữ của nấc; lưới theo bề ngang khung đo bằng `GeometryReader` nền, chưa đo ⇒ 343 pt) — không đo nội dung nên không giật lúc xổ. `PlaylistItemRow.coverHeight(for:)` mở ra cho phép ước lượng.
- Màn nghe nhạc không đổi.
- `check_architecture.py` vẫn chỉ đỏ vi phạm cũ `JSDom.swift`. Chưa build trên macOS (máy Windows) — kiểm bằng CI; chưa thử trên máy.

## [1.3.1222] - 2026-12-05

### feat: danh sách bài / tập trong playlist theo Kiểu hiển thị của loại Video / Âm thanh, ngăn kéo playlist thêm Kiểu hiển thị và bộ lọc NSFW

- Anh Bửu 2026-12-05: "danh sách phim, nhạc trong playlist chưa theo config kiểu hiển thị"; duyệt cách hiểu Javis trình lại và thêm "ngăn kéo có các option không hiển thị nsfw/hiển thị tất cả/chỉ nsfw".
- `PlaylistDetailView` đọc `BookListLayoutPreferences` theo loại playlist: video ⇒ scope Video, nhạc ⇒ scope Âm thanh (cùng cài đặt với Kệ khi chọn chip loại đó, Cài đặt › Kiểu hiển thị danh sách ghi rõ "cả playlist video / nhạc"). Danh sách: `PlaylistItemRow` có `rowSize` — bìa (cao 52 ở nấc mặc định, phóng theo tỉ lệ bìa Kệ) và chữ theo "Cỡ dòng", nấc gọn tên một dòng; panel theo nấc. Lưới / Chỉ bìa: `ScrollView` + `LazyVGrid` theo số cột, thẻ mới `PlaylistItemGridCard` (bìa `RemoteCoverImage` 16:9 / 1:1; Lưới: tên 2 dòng + "số thứ tự · nghệ sĩ / tên phim"; Chỉ bìa: dải chữ `CoverCaptionStrip`; mục đang phát viền màu nhấn + vòng loa), đầu trang + hàng nút phát ở trên lưới, nhấn giữ thẻ ⇒ "Xoá khỏi playlist". Đang "Sắp xếp lại" luôn hiện kiểu danh sách (kéo tay nắm cần `List`).
- Ngăn kéo `…` của trang chi tiết: thêm "Kiểu hiển thị" (mở `BookListLayoutSheet` của scope tương ứng) và nhóm "NSFW" ba lựa chọn Không hiển thị NSFW / Tất cả / Chỉ NSFW — chính bộ lọc NSFW của Kệ (`ShelfNsfwFilterState`, đồng bộ công tắc NSFW chung như cũ), tách thành view dùng chung `ShelfNsfwFilterDrawerRows` (ngăn kéo Kệ dùng lại; bỏ `ShelfView+NsfwFilter.swift`).
- Mục playlist hiện theo bộ lọc đó ở trang chi tiết và thẻ tab Playlist (`ShelfNsfwFilter.visibleItems(of:)` → `PlaylistRepository.visibleItems(of:includeNsfw:onlyNsfw:)`; "Chỉ NSFW" mà công tắc chung tắt ⇒ không còn mục). Đầu trang ghi "Đang ẩn N mục không phải NSFW" khi ở Chỉ NSFW; bộ lọc ẩn hết mục ⇒ "Không có … nào để hiện" thay vì "Playlist chưa có …".
- Phát từ trang đang "Chỉ NSFW" chỉ phát mục NSFW: `PlaylistPlaybackLauncher.play(onlyNsfw:)` → `startAudio` / `startVideo(onlyNsfw:)` → `PlaylistPlaybackQueue.onlyNsfw` (giữ qua `refresh`); `AudioPlaylistQueueList` / `VideoWatchPlaylistQueueList` lọc theo cờ của hàng đợi.
- Không đổi: lưới thẻ 2 cột của tab Playlist (không theo kiểu hiển thị), dải playlist ở màn nghe / màn xem phim (cỡ hàng cũ).
- `check_architecture.py` vẫn chỉ đỏ vi phạm cũ `JSDom.swift`. Chưa build trên macOS (máy Windows) — kiểm bằng CI; chưa thử trên máy.

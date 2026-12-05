# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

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

## [1.3.1221] - 2026-12-04

### docs: README bỏ Google Cloud TTS khỏi bảng engine và dòng API key; allowlist kiến trúc bỏ mục của GoogleTTSService đã xoá

- Rà sót sau 1.3.1220 (gỡ Google TTS): `README.md` còn hàng "Google Cloud TTS" trong bảng engine TTS, dòng "API key Google TTS" ở phần build và chữ "Google" trong cây thư mục `Services/TTS/` (thay bằng vtts) — bỏ.
- `Scripts/architecture_allowlist.json` còn miễn trừ `MULTI_PRIMARY_TYPES` cho `Sources/Services/TTS/Google/GoogleTTSService.swift` (file đã xoá) — bỏ. `check_architecture.py` vẫn chỉ đỏ vi phạm cũ `JSDom.swift`.
- Không đổi code Swift.

## [1.3.1220] - 2026-12-04

### feat: gỡ trình đọc Google Cloud TTS — máy đang chọn Google chuyển sang Siri, dọn sạch cài đặt và từ điển phiên âm riêng của Google

- Anh Bửu 2026-12-04: "giúp tôi gỡ google tts"; duyệt cách hiểu Javis trình lại (máy đang chọn Google ⇒ Siri, xoá sạch dữ liệu Google trên máy như lúc gỡ một TTS tiện ích, CI thôi nhồi key; secret trên GitHub anh tự xoá).
- Gỡ trình đọc `tool == "google"` (REST `readaloud.googleapis.com` + API key): `GoogleTTSService` + `GoogleVoice`, sheet chọn 6 giọng `GoogleVoicePickerList`, `case .google` của `TTSVoiceEngine` / `TTSVoicePreviewPlayer.Request`, dòng "Google Cloud TTS (Online)" của Picker trình đọc, khối "Trạng thái Key hệ thống" + ô API key cá nhân, Stepper số đoạn / độ dài đoạn của Google ở Cài đặt TTS, ô "Google" của popup Lưu ở sheet Thêm từ phiên âm, chip "GGL", tên "Google" ở hub Cài đặt TTS và khối đầu phiên log.
- Gỡ phần chỉ Google có: nạp gộp nhiều đoạn trong một request (`GoogleBatchPrefetch`, `TTSNextChapterPrefixCache+GoogleBatch`, `TTSNextChapterPrefixSynthesizer.googleBatch`, `TTSBatchAudioPayload`), `googlePrefetchCount`, nhánh Google ở `playGoogleTTS` / nạp trước / prefix + chunk 0 chương kế / lượt thử online nền / thử giọng, `googlePitch` trong `TTSPreparedNextChapterKey` và khoá tổng hợp (`TTSSynthesisIdentity` giữ ô số 0 ở chỗ cũ ⇒ khoá của NghiTTS / VieNeu / vtts / tiện ích không đổi), lỗi `GoogleTTSService` trong `RemoteTTSAttemptPolicy`. `TTSManager+RemoteBatchPrefetch.swift` đổi tên `TTSManager+RemotePrefetchDispatch.swift` (chỉ còn dọn task + xếp hàng từng đoạn cho TTS tiện ích).
- `GoogleTTSRetirement` (khuôn `LuatNhanRetirement`, gọi **dòng đầu** `TTSManager.init`, kiểm mỗi lần mở app, chỉ ghi log khi có dọn): `ttsTool == "google"` ⇒ `system` (Siri — cũng là mặc định khi chưa chọn gì); xoá `googleRate` / `googlePitch` / `googleVoice` / `googleChunk` / `googlePrefetchCount` / `googlePrefetchDelay` / `google_cloud_tts_custom_api_key`; có công tắc "Phiên âm tiếng Nhật" / từ điển phiên âm riêng của Google ⇒ `TTSToolDataCleaner.removeAll(forTool: "google")`. Phải chạy trước khi đọc `ttsTool` vì `isExtensionTool` không còn loại `"google"` (giá trị sót sẽ bị coi là TTS tiện ích không có đường dẫn).
- Khôi phục sao lưu cũ: `BackupSettingsArchiver` chặn các khoá trên ở cả hai chiều và đổi `ttsTool` = `"google"` thành Siri; `TTSToolPhoneticDictionary.mergeBackup` bỏ nhánh `google`.
- Giữ nguyên: giọng dự phòng, mục "TTS online" (thử lại + timeout), `RemoteTTSSynthesisCoordinator` — nay chỉ phục vụ TTS tiện ích. Không đụng Google Drive, Gemini / Chế độ AI Google, tìm Google trong trình duyệt / Reader.
- CI: `build-ipa.yml` bỏ `GOOGLE_CLOUD_TTS_API_KEY` ở hai `env`, ở tham số `xcodebuild archive` và khối `plutil` nhồi vào IPA; `project.yml` bỏ khoá Info.plist. Tài liệu: `AGENTS.md`, `.claude/rules/tts.md` (bảng còn 3 đường tổng hợp), `tts-vieneu.md`, `ci-release.md`, `network-dns.md`; `rules.md` chỉ thêm ghi chú "đã gỡ" ở hai mục luật nạp gộp Google (1.3.332 / 1.3.334) và sửa câu Stepper của Google — các bài học cũ giữ nguyên làm lịch sử.
- Chưa build trên macOS (máy Windows) — kiểm bằng CI; chưa thử trên máy.

## [1.3.1219] - 2026-12-04

### fix: AI Anthropic tự gửi lại không kèm temperature khi model mới (Opus 4.7 trở lên, Sonnet 5, Fable…) báo lỗi 400

- Anh Bửu 2026-12-04 gửi log 1.3.1218 (build 1421): `❌ 🤖 [AI] Anthropic Claude lỗi: Lỗi Anthropic API (HTTP 400: … "`temperature` is deprecated for this model.")`. Dòng model Claude mới bỏ tham số lấy mẫu (Opus 4.7 / 4.8 / 5 / 5.5, Sonnet 5, Fable trả 400; Sonnet / Haiku 5.5 từ chối giá trị khác mặc định), mà `AnthropicClient` luôn gửi `temperature` của cấu hình (mặc định 0,3) ⇒ mọi lượt chat AI, quét name, tóm tắt ngữ cảnh, "Kiểm tra kết nối" của provider kiểu Anthropic với các model này đều hỏng.
- Sửa (`AnthropicClient+TemperatureFallback`): `sendChat` đi qua `sendMessages`, `sendChatStreaming` qua `openMessagesStream`. Lỗi HTTP 400 (proxy: 422) mà thân lỗi có chữ "temperature" ⇒ gửi lại **ngay, cùng key** (không tính là lỗi của key, không đổi key), bỏ hẳn khoá `temperature` khỏi JSON (`AnthropicMessageRequest.droppingTemperature`), và nhớ model đó trong phiên app (`temperatureRejectedModels`) ⇒ các lượt sau bỏ tham số từ đầu, mỗi phiên chỉ tốn một lượt hỏng. Lượt gửi lại vẫn lỗi thì báo lỗi như cũ, không vòng lại.
- Không ghi cứng danh sách model: model cũ (Opus 4.6, Haiku 4.5…) và proxy kiểu Anthropic vẫn nhận `temperature`, nên thanh Temperature ở Cấu hình AI giữ nguyên. Không nâng `anthropic-version` (bản `2026-10-21` từ chối `temperature` ở mọi model). `OpenAIClient` không đổi (GPT-5 / dòng o cũng từ chối `temperature` khác 1 nhưng chưa thấy trong log).
- Log `⚠️ [AI] Anthropic model <tên> không nhận temperature (HTTP 400) — gửi lại không kèm tham số này` (một lần mỗi model mỗi phiên, chỉ ghi khi bật log).
- Theo dõi: không còn `temperature`, Opus 5.5 / Sonnet 5.5 mặc định bật suy nghĩ thích ứng, phần suy nghĩ ăn vào `max_tokens: 4096` cố định ⇒ câu trả lời dài (quét name nhiều chương) có thể bị cắt cụt; chưa nâng vì model cũ / proxy giới hạn 4096–8192 sẽ trả 400.
- Dòng `❌ [google_tts - tts] Response.error: JSON Parse error: Unexpected EOF` cùng log là script tiện ích Google TTS gặp phản hồi rỗng (mạng chập chờn), `RemoteTTSAttemptPolicy` vẫn thử lại — không sửa.
- Chưa build (máy Windows); chưa thử trên máy. Thử: Cấu hình AI › provider Anthropic chọn model Opus 4.7 trở lên ⇒ "Kiểm tra kết nối" trả lời được; chat AI trong Reader chạy.

## [1.3.1218] - 2026-12-03

### fix: token <n> đọc 一百二百 thành "100, 200" thay vì cộng dồn ra 300

- Anh Bửu 2026-12-03: câu `挣个一百二百的` qua rule `挣个<n>的` ra "kiếm được 300". `一百二百` là cách nói "một hai trăm" (100 hoặc 200), nhưng `parseSmallChineseNumeral` cộng dồn 一百 + 二百; nhánh liệt kê `enumeratedNumbers` chỉ bắt chữ số trần liền nhau (`一两百`, `三四百`), không bắt hai số trọn vẹn cùng đuôi bậc.
- `QuickTranslationNumberFormatter.repeatedUnitNumbers` (chạy trước `enumeratedNumbers` trong `renderNumeral`): cắt sau mỗi lần gặp chữ bậc cuối chuỗi, được ≥ 2 phần; mỗi hệ số không rỗng, bắt đầu bằng chữ số hoặc `十`, mọi hệ số cùng dãy chữ bậc, không có `零` / `〇` ⇒ liệt kê, nối `, ` như `三四百`. `一百二百` / `一百两百` → 100, 200; `三千四千`, `一万两万`, `十万二十万`, `三千万五千万` tách đúng; phần tự là dạng liệt kê tách tiếp (`三四百五百` → 300, 400, 500).
- Số thật giữ nguyên (soát bằng bản port Python 1-1 của các hàm): `两万万` = 2·10⁸ (hệ số sau rỗng), `一千万一千` = 10001000 (hệ số bắt đầu bằng bậc), `一万一千万` (dãy bậc khác nhau), `三百二十`, `两万四千`, `一万二`, `三百四五十` → 340, 350.
- Sửa thẳng Swift: thư mục tham chiếu `Docs/Plans/token-so-lon/` (`fix.py`, `compare1.py`) không có trong repo / trên máy này nên chưa đo lại trên 6 truyện. Matcher (`isNumber`, chọn độ dài) không đổi — chỉ đổi cách **đọc** cụm đã khớp. Chưa build (máy Windows).

## [1.3.1217] - 2026-12-03

### docs: tách "Lọc name local" khỏi rules/translation.md sang rules/name-filter.md

- Anh Bửu 2026-12-03 chọn ở `/doctor`: ba đoạn "Lọc name local" (danh sách hậu tố / tiền tố / họ / "Không phải name", bộ chữ của luật, bộ lọc LAC + luồng Reader) chiếm ~55k / 88k ký tự của `.claude/rules/translation.md` ⇒ mọi lần sửa code dịch thuật đều nạp thêm ~14k token (ước tính) không liên quan, và file vượt ngưỡng cảnh báo file lớn (~40k ký tự).
- Chuyển nguyên văn sang `.claude/rules/name-filter.md` (`paths`: `Sources/Services/Translation/NameFilter/**`, `Sources/Views/Reader/NameFilter/**`, `Tools/lac-export/**`); `translation.md` còn 32,4k ký tự + một dòng trỏ sang file mới; bảng "Ghi chú theo phân hệ" của `AGENTS.md` thêm dòng `name-filter.md`. Màn lọc name trong Reader (`Sources/Views/Reader/NameFilter/**`) trước không nạp ghi chú nào, nay nạp file mới.
- Không đổi code.

## [1.3.1216] - 2026-12-03

### feat: Gộp vào Từ Điển Chung tự nhập luôn vào VietPhrase, lỗi thì khôi phục bản cũ; tiêu đề cách nút ‹ / ⌄ xa hơn, vùng chạm rộng hơn; sheet Thông báo chỉ còn nấc cao nhất

- Anh Bửu 2026-12-03: "khi bấm gộp từ điển hãy tự động nhập vào vp mới luôn giúp tôi, nhớ có cơ chế rollback nếu lỗi nhé" — duyệt qua `/restate`, chọn bảng hỏi kiểu B (bảng chọn từ đáy màn) ở mockup.
  - Hàng "Gộp vào Từ Điển Chung" (màn Từ điển) hỏi trước: "Gộp N từ chỉnh sửa và M từ đã xoá vào VietPhrase chung. Danh sách từ chỉnh sửa về 0. Lỗi thì tự khôi phục." — "Gộp và nhập vào VietPhrase" / "Huỷ".
  - Gộp xong tự nhập (`DictionaryMergeTask.importMergedResult` ⇒ hàng đợi `GlobalDictionaryEditor.importMergedVietPhrase` ⇒ `DictionaryMergeImporter`, file mới): sao lưu `VietPhrase.dat` + `CustomVietPhrase.txt`, dựng `.dat` vào file tạm (đường cũ xoá file thật trước rồi mới dựng), nạp thử, số từ phải bằng đúng file gộp, thay file thật + xoá lớp sửa đổi, nạp lại và kiểm lần nữa. Bước nào lỗi ⇒ chép lại cả hai bản sao lưu, nạp lại, báo "Nhập lỗi, đã khôi phục VietPhrase cũ: …"; file gộp giữ lại ở màn Thông báo (Nhập vào VietPhrase = thử lại / Xuất file / Bỏ qua).
  - Thanh tiến độ: nửa đầu gộp, nửa sau nhập (dòng chú thích đổi theo bước). Xong ⇒ toast "Đã gộp và nhập N từ vào VietPhrase" ở màn Từ điển; hàng ghi "Đã nhập N từ vào VietPhrase". "Bỏ qua" khoá lúc đang nhập.
  - Bỏ `applyToVietPhrase` / `backUpBaseDictionary`; `refreshFromDisk` không còn đổi trạng thái khi đang chạy.
- Anh Bửu: "sửa lại title cách nút back và nút mũi tên xuống xa hơn một chút, cho vùng bấm nút back và nút xuống rộng hơn".
  - Nút ‹ (`HeaderBackButton`): khung chạm 38 → 44pt, mũi cách tiêu đề ~8 → ~12pt (`titleOverlap` 17 → 19). Nút ⌄ / ✕ trước tiêu đề (`HeaderLeadingIconButton`): khung 36 → 44pt (`HeaderMetrics.leadingIconFrameWidth` mới), cách tiêu đề ~10 → ~14pt (`titleOverlap` 10 → 14). Phần khung thêm nằm dưới tiêu đề (tiêu đề không nhận chạm).
  - Đổi hằng dùng chung ⇒ áp cho mọi chỗ dùng hai nút: trang con trong sheet, trang con của hub, header Reader / truyện tranh / màn nghe (`backFrameWidth` — chỉ rộng vùng chạm), Từ điển, Kiểm tra nguồn / tiện ích, Lọc name local, Tìm trong chương, Trợ lý AI toàn màn, ✕ thoát chọn nhiều của Kệ / Lịch sử lọc.
- Anh Bửu: "sheet thông báo chỉ có nấc cao nhất thôi, bỏ nấc giữa màn hình".
  - Sheet đo trước (`PremeasuredSheetController`) ở trang lớn chỉ còn nấc `.large` (trước giữ cả nấc vừa khít của trang nhỏ ⇒ kéo xuống dừng giữa màn); kéo xuống là đóng. Áp cho mọi trang lớn: Thông báo + kiểm tra nguồn của sheet hub, trang lớn của sheet "+" kiểu hub.
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1215] - 2026-12-03

### feat: màn Thêm / Sửa rule — header chỉ còn tiêu đề và Lưu; thẻ Dịch cùng khuôn thẻ Mẫu, mọi hàng một dòng

- Anh Bửu 2026-12-03 chọn kiểu C ở mockup ("3 nút liên tiếp nhìn hơi xấu", "Chỉnh mockup ô dịch giống ô mẫu", "không được xuống hàng").
- Header: "?" bên trái mở Hướng dẫn viết rule (thay nút sách bên phải), tiêu đề, chữ "Lưu" góc phải (`headerTextButton`, xám khi chưa lưu được; vẫn mở popup lưu như nút cũ). Bỏ thanh Lưu dưới đáy (`DefinitionFooterBar`).
- Thẻ Mẫu: nút ⧉ chép mẫu dời từ header vào hàng đầu thẻ (trước dán / xoá).
- Thẻ Dịch: hàng đầu "Dịch" + "chạm {i} để chèn" + chép / dán / xoá, ô nhập, dải chip `{i}` một hàng kèm trạng thái ngắn ("đã dùng đủ" / "N chưa dùng" / "vượt số token", `QuickTranslationRuleCaptureChipsView(isCompact:)`), vạch ngăn, aa…AA. Chữ phụ một dòng, dài thì cắt "…".
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1214] - 2026-12-03

### feat: bỏ hộp hỏi "Bỏ thay đổi?" — sheet đang sửa dở vuốt xuống / chạm ra ngoài là đóng luôn

- Anh Bửu 2026-12-03: "tôi muốn bỏ đi việc hỏi lại khi đang sửa lở dở mà đóng nữa".
- Gỡ `confirmDiscardOnSwipe` (1.3.641–1.3.1213: sheet có nội dung chưa lưu thì chặn vuốt / chạm ngoài và hỏi "Bỏ thay đổi?") ở cả 12 màn: Thêm / Sửa rule dịch, màn Sửa từ (VP / Name / danh sách chữ Hán), Sửa mục từ điển gốc, trình sửa script tiện ích, Bộ lọc tiện ích, Sửa JSON nguồn Legado, Tạo playlist, Ghi chú của Reader, Token tùy chọn, Bộ ngoặc, Nhân bản giọng VieNeu. Nay đóng thẳng, phần đang sửa dở mất như đã chọn "Bỏ thay đổi".
- Màn Thêm / Sửa rule vẫn xoá bản nháp khi người dùng tự đóng (trước làm trong nút "Bỏ thay đổi"): bộ chặn cũ đổi thành `.onUserDismissSheet { … }` (`SheetUserDismissModifier` + `SheetUserDismissProbe`, delegate trung gian `SheetDismissDelegateProxy` báo `presentationControllerDidDismiss` — chỉ lượt đóng do người dùng, không báo khi màn tự đóng sau khi lưu), không chặn lượt đóng nào nữa. Nhân bản giọng VieNeu vốn dọn mẫu tạm / huỷ lượt lưu dở ở `onDisappear`.
- Bỏ các thuộc tính `isDirty` chỉ còn dùng cho hộp hỏi. Tài liệu: `ui-conventions.md` (mục Header trang & sheet, Sheet cao vừa nội dung).
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1213] - 2026-12-02

### feat: thay thế TTS khớp cụm nhiều từ (có khoảng trắng, dấu ở giữa); thêm từ điển phiên âm chung cho mọi trình đọc — ô "Tất cả trình đọc" ở popup lưu, từ điển riêng vẫn thắng

- Anh Bửu 2026-12-02: "cho thay thế tts áp dụng khoảng rộng hơn thay vì chỉ token … có thể thay thế với nhiều từ, có khoảng trắng, dấu ở giữa", "thêm một từ điển chung khi chọn lưu option tất cả thì lưu vào đó, vẫn ưu tiên từ điển riêng mỗi tts hơn", lý do "thay thế tts đang bị trùng bởi từ điển phiên âm"; duyệt bản diễn đạt, màn từ điển chung đặt "trong nghe truyện (TTS)", có công tắc mặc định bật.
- **Thay thế TTS khớp cụm** (`TTSReplacementPlan`, lượt 0 mới trước hai lượt từ / ký hiệu): mẫu nhiều từ, có khoảng trắng, có dấu câu ở giữa ("Hàn Lập", "Mr. Smith", "Taj,") thay cả chuỗi khi các từ / dấu liên tiếp trùng mẫu — không phân biệt hoa thường, nhiều khoảng trắng coi như một, chỉ khớp trọn từ ("Kamar" vẫn không khớp trong "Kamar-Taj"), cụm dài hơn thắng, chữ vừa thay không bị luật khác thay tiếp. Luật một từ / một ký hiệu giữ như cũ. Kiểm tra mẫu (`TTSReplacementRuleValidator`) bỏ lỗi "Không phải 1 token", chỉ còn lỗi mẫu rỗng / có khoảng trắng đầu-cuối; dòng xanh mô tả "Luật cụm". `matchKey` gộp khoảng trắng ⇒ "Hàn  Lập" và "Hàn Lập" là một mẫu.
- **Từ điển phiên âm chung** (nhánh `*` của `TTSToolPhoneticDictionary`): áp cho NghiTTS, VieNeu, vtts, Siri, Google và mọi TTS tiện ích; khớp mọi từ, giữ dấu; từ nào từ điển riêng của trình đọc có mục thì dùng mục riêng. Cài đặt › Nghe truyện (TTS) › Chung có hai hàng mới: "Từ điển phiên âm chung ›" (tìm, thêm, sửa, xoá, nhập, xuất) và công tắc "Áp dụng từ điển phiên âm chung" (mặc định bật). Popup "Lưu từ phiên âm" có ô **"Tất cả trình đọc"** đầu danh sách; chip gợi ý badge "CHG". Có trong Sao lưu (cùng file).
- Tài liệu: `tts.md` (luật cụm, từ điển chung).
- Sửa lỗi biên dịch CI của 1.3.1212: `TTSPhoneticSuggestionBuilder.suggestions` là `public` mà tham số `toolHits` dùng kiểu `internal` ⇒ hạ hàm về `internal` (mọi chỗ gọi trong app).
- Chưa build (máy Windows), chưa thử trên máy. Luật thay thế một từ cũ không tự chuyển sang từ điển chung. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

## [1.3.1212] - 2026-12-02

### feat: chip gợi ý từ điển Siri / Google / tiện ích ở màn Thêm từ; bỏ ô "Gốc" (sheet Copy gốc) và ô "Đọc" của menu bôi đen; nhãn "Từ gốc" không xuống dòng

- Anh Bửu 2026-12-02: "thêm chip gợi ý từ điển Siri/Google/tiện ích vào màn Thêm từ", "bỏ bôi đen mở sheet copy từ gốc, xoá sheet copy gốc luôn, xoá, bôi đen đọc luôn", "sheet thêm từ mới, chữ từ gốc bị xuống hàng, đừng cho nó xuống hàng".
- **Chip gợi ý** của màn Thêm từ (và Sửa từ) có thêm một chip cho mỗi trình đọc Siri / Google / TTS tiện ích có mục cho từ gốc: badge "SIR" / "GGL" / ba chữ đầu tên tiện ích, VoiceOver đọc tên trình đọc; nhấn giữ ⇒ "Xoá khỏi từ điển <trình đọc>" như chip NGI / VIE / VTT (`TTSPhoneticSuggestion.Origin.toolLibrary` + `tool` / `toolName` / `toolBadge`, `TTSToolPhoneticDictionary.hits(for:)`).
- **Menu bôi đen của Reader**: bỏ ô "Gốc" và xoá hẳn sheet Copy nội dung gốc (`ReaderCopyOriginalOverlayView`, `openCopyOriginalPanel`, `commitCopyOriginal`, cờ `showingCopyOriginalSheet`); bỏ ô "Đọc" (đọc nhanh chữ bôi đen bằng Google / Siri — `readSelectedText`). Lưới còn 2 hàng × 4: Phiên âm · Copy · Ghi chú · Dấu trang / Dịch · Thay thế · Tìm · Xoá, cột "Nghe" giữ nguyên; bong bóng hẹp lại 327 → 275pt. Ô "Copy" (chép chữ đang hiện) vẫn còn.
- **Nhãn đầu hàng không xuống dòng** (`definitionRowLabel()`): một dòng, nhãn dài hơn 36pt ("Từ gốc") giãn theo chữ — áp cho mọi màn kiểu panel Dịch.
- Tài liệu: `ui-conventions.md` (mục mới "Menu bôi đen của Reader", bỏ Copy gốc khỏi danh sách panel), `tts.md`, `reader-text-pipeline.md`.
- Chưa build (máy Windows), chưa thử trên máy. `check_architecture.py`: chỉ còn vi phạm cũ `JSDom.swift`.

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

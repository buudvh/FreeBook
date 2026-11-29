# CHANGELOG - Nhật ký Thay đổi CodeGraph Tàng Công Các

Tài liệu này ghi nhận lịch sử thay đổi, cập nhật của bộ tài liệu CodeGraph sống (Living Documentation) trong dự án **Tàng Công Các**.

## [1.3.1166] - 2026-11-29

### feat: lọc name local mở toàn màn hình như màn AI, thêm Tiếp nối lần lọc trước, Lưu xong về chọn chương tiếp theo và bỏ name mở đầu / kết thúc bằng 宗门

- Anh Bửu 2026-11-29: "làm thêm option chương trước kia lọc như AI nhé", "sửa lại sheet lọc name local thành full màn hình luôn, kiểu như AI", "thêm vp/name xong thì trở về lọc name local và chọn chương tiếp theo", "mấy name bắt đầu bằng chữ tông môn thường đều là rác, hơn nữa địa điểm cũng không có cái gì tên tông môn, sửa cái này luôn".
- Toàn màn hình: Reader › "…" › "Lọc name local" mở bằng `fullScreenCover` thay cho sheet kính (`ReaderView+LocalNameFilter`). Nút ⌄ đứng trước tiêu đề "Lọc name local" như màn Trợ lý AI (`pageTitle(_:leadingIcon:)` + `HeaderLeadingIconButton`), bỏ vạch kéo; đóng vẫn đi `onDisappear` → `closeSheet` nên huỷ lượt lọc / giữ gói tạm như cũ.
- Tiếp nối lần lọc trước: kho mới `LocalNameFilterResumeStore` (khoá `localNameFilterResumeByBook`, riêng của Lọc name local, không dùng chung điểm tiếp nối của quét tên AI; Đổi nguồn chép, xoá truyện xoá) giữ chỉ số chương cuối đã đọc của lượt gần nhất ra màn duyệt hoặc không ra name — kể cả bấm Dừng; lượt lỗi / huỷ không ghi (`LocalNameFilterSession.endHistory`). Phạm vi lọc tách sang `LocalNameFilterSheet+Scope` (file `+Setup` từ 386 xuống 247 dòng), thêm hàng "Tiếp nối lần lọc trước" ngay dưới "Chương đang đọc" — chỉ hiện khi truyện đã có điểm tiếp nối, ghi tên chương (không "ch.N"), hết chương thì mờ "Đã lọc hết chương đã tải". Mặc định như AI: còn chương sau điểm tiếp nối ⇒ Tiếp nối, không thì chương đang đọc, không còn ⇒ chương đầu tiên.
- Lưu xong về chọn chương tiếp: màn duyệt luồng local không tự `dismiss()` sau khi Lưu nữa (gọi là đóng cả màn toàn màn; luồng AI giữ nguyên). `LocalNameFilterSheet.save` đưa phiên về bước chọn ngay (`leaveReview`, gói tạm do lượt lưu xoá / ghi lại như cũ), phạm vi về mặc định ⇒ chọn sẵn "Tiếp nối lần lọc trước", không mở lại trang Lịch sử lọc dù gói mở từ đó.
- Luật rác R6 `sect_generic` (đợt 11, `LocalNameFilterJunkRules`, ngay sau R1, chỉ name chưa có): ≥ 3 chữ mở đầu hoặc kết thúc bằng 宗门 ⇒ bỏ — tông môn thật kết thúc bằng 宗 / 门 / 派. Python 11 truyện (bản tham chiếu `lacpipe.py`, bản cũ `lacpipe_before_r6.py`, bản vá `round17_patch_sect.py`): bỏ đúng 5 hàng 州城大宗门, 强势宗门, 宗门藏器阁, 麾下宗门, 邪魂师宗门 (4 cụm đầu anh đã có trong "Không phải name"), không mất name nào; truyện thứ 12 không đổi.
- `.claude/rules/translation.md`: ghi toàn màn hình, Tiếp nối, Lưu xong về bước chọn, đợt 11.
- Chưa build (máy Windows); chưa thử trên máy.

## [1.3.1165] - 2026-11-29

### feat: lọc name local thêm công tắc Ưu tiên tên Nhật, tên người chưa có trong từ điển ghép thành romaji như 山中莉野 ⇒ Yamanaka Rino

- Anh Bửu 2026-11-28 duyệt plan tên Nhật phương án A + B, 2026-11-29: "Làm tiếp phiên âm tên Nhật đi". Hàng "Ưu tiên tên Nhật" ở mục Tuỳ chọn của sheet Lọc name local, dưới hai hàng Latin; theo truyện, mặc định tắt (`LocalNameFilterLatinPreferenceStore.japanese`, khoá `localNameFilterJapaneseByBook`; Đổi nguồn chép, xoá truyện xoá).
- Bảng đóng trong app `Sources/Resources/Translation/NameFilterJapaneseNames.json` (định dạng 1, 0,9 MB: 16.278 họ · 21.416 tên · 2.068 chữ, sha256 91005bfe…), sinh bằng `Tools/lac-export/export_jp_names.py`: lớp A học từ VietPhrase của anh (mục "Họ Tên" romaji), lớp B mecab-ipadic (NAIST, giấy phép ở `Docs/ThirdParty/mecab-ipadic-COPYING.txt`; khoá chữ Nhật đổi sang giản thể bằng bảng OpenCC), lớp C cách đọc theo từng chữ để đoán nửa còn thiếu. Công cụ đã siết: âm tiết Hepburn chặt, mọi từ phải viết hoa, bỏ kính ngữ (san, chan, kun…), khoá một chữ học từ VP phải trùng cách đọc của chữ đó hoặc mecab-ipadic — bỏ được 绯 = "Phi", 石 = "Stone", 桑 = "san".
- Lõi `LocalNameFilterJapaneseNames` (`NameFilter/Japanese/`) chép đúng `jp_compose` của bản tham chiếu: cả từ ⇒ họ + tên đều có trong bảng (ưu tiên họ 2 chữ, ít nửa từ mecab-ipadic) ⇒ họ + tên đoán theo chữ ⇒ tên + họ đoán theo chữ. `LocalNameFilterMeaningBuilder.person` gọi ngay sau bước tên kiểu Latin có tiền / hậu tố, trước bước Hán-Việt; danh xưng giữ như cũ. Nửa lấy từ mecab-ipadic hoặc đoán theo chữ ⇒ nhãn "đoán". Bảng đọc lười một lần, thiếu / hỏng ⇒ log ❌ và như tắt.
- Dấu gói tạm chỉ thêm dòng `jp=1` khi bật ⇒ gói cũ và truyện không bật giữ nguyên dấu, không ghép lại. Bật công tắc ⇒ gói tạm của truyện ghép lại tên người một lần (nghĩa đã sửa tay giữ). Log cuối lượt lọc thêm "Nhật bật" / "Nhật bật nhưng thiếu bảng", số "đoán" gộp cả Latin.
- Đo bản tham chiếu Python (`name_meaning.py` + `lacpipe.py`, env `JP=1`): đánh giá trên 10 % mục "Họ Tên" của VP giữ lại không cho học — ghép được 75 %, đúng 64 % (phần không đoán đúng 88 %). Naruto: 漩涡鸣人 Uzumaki Naruto, 宇智波佐助 Uchiha Sasuke, 日向雏田 Hyuga Hinata, 奈良鹿丸 Nara Shikamaru; 2 name mới đổi: 山中莉野 ⇒ Yamanaka Rino, 山中三丰 ⇒ Yamanaka Mitoyo (đều "đoán"). Truyện Trung (sumuoi) bật nhầm: 6 / 279 hàng thành romaji (司正 ⇒ Tsukasa Tadashi, 宝华仙子 ⇒ Takara Hana tiên tử) ⇒ lời "?" dặn chỉ bật cho truyện bối cảnh Nhật.
- `.claude/rules/translation.md`: ghi công tắc + bảng + cách đo.
- Chưa build (máy Windows); chưa thử trên máy.

## [1.3.1164] - 2026-11-29

### feat: lọc name local bỏ dòng chữ lỗi mã hoá và mảnh cắt ra từ tên kỹ năng, pháp bảo trong ngoặc 【】

- Anh Bửu 2026-11-29 gửi file xuất màn duyệt + chữ truyện của truyện thứ 12 (truyện tu tiên, 262 chương từ ch.238). Đối chiếu với bản Python: khớp (khác biệt còn lại do VP riêng của anh). Truyện này lộ hai kiểu rác mới trong 158 name mới.
- M1 — chương lỗi mã hoá: 377 dòng của truyện là chữ UTF-8 bị đọc nhầm kiểu GBK (锛 = "，", 銆 = "、" / "。"), LAC nhận ra rác 銆銆, 鑳界, 璧峰, 纴旋村. `LocalNameFilterChapterReader` nay bỏ dòng có ≥ 2 chữ 锛 / 銆 ngay sau bước chuẩn hoá chương — áp cho cả bộ gắn nhãn LAC lẫn bộ luật. 11 truyện thử không có dòng nào như vậy.
- B1 `bracket_fragment` (`LocalNameFilterJunkRules+Brackets`, xét trong luật rác ngữ cảnh, chỉ name chưa có): name ≥ 3 lần mà ≥ 60 % số lần nằm bên trong một đoạn 【…】 dài hơn nó, và không đoạn nào đúng bằng nó ⇒ mảnh của tên dài: 中天正本 ⊂ 【中天正本冲和炁】, 入海玄 ⊂ 【走蛟入海玄真秘要】, 丹阳真人 ⊂ 【含光丹阳真人】, 卅炁, 天仙秘授, 煌明, 司玄, 九皋窅冥镇, 溟渎玄, 降阎魔尊, 金刚坛城… Nội dung ngoặc tách ở : ： ( （ ) ） 、 ， , · khoảng trắng, để bảng hệ thống kiểu 【技艺:五禽拳桩功(入门)】 không làm mất tên kỹ năng (bản đầu chưa tách đã bắt nhầm 五禽拳桩功).
- Python 11 truyện: không đổi hàng nào. Truyện thứ 12: bỏ 17 hàng (4 do lỗi mã hoá + 13 mảnh trong 【】), không mất name nào, không thêm hàng nào.
- Bản tham chiếu `lacpipe.py` + `lac_tokens.py` đã vá trước (bản cũ `lacpipe_before_dot9.py`, `lac_tokens_before_dot9.py`, bản vá `round15_patch_dot9.py`). `.claude/rules/translation.md`: ghi đợt 9.
- Rác còn lại trong truyện này là cấp bậc / cụm chung riêng của truyện (水炁真君, 火炁真人, 仙门真人, 真人真君, 仙修, 生克, 养炁, 三大院, 禅林古刹…) — chưa có luật chung tách được, cần thêm vào "Không phải name".
- Chưa build (máy Windows); chưa thử trên máy.

## [1.3.1163] - 2026-11-29

### fix: màn Sửa từ ở các danh sách Hậu tố, Tiền tố, Không phải name, Họ và token mở cao vừa nội dung thay vì cả màn

- Anh Bửu 2026-11-29: "Tôi yêu cầu sheet sửa từ hiển thị vừa đủ sao bạn làm full". Từ 1.3.1114 chỉ màn Sửa từ có hàng phụ (mở từ màn duyệt lọc name local) mở nấc vừa khít nội dung; màn Sửa từ chế độ danh sách vẫn luôn mở toàn màn (`.large`).
- `DictEntryEditSheet+FittedDetent.usesFittedDetent` nay gồm cả chế độ danh sách — Hậu tố, Tiền tố, Không phải name (Chung và riêng truyện), Danh sách họ (`<ho>` và họ của bộ lọc), token tùy chọn; cả lúc Sửa lẫn lúc Thêm ⇒ bộ nấc `[.height(vừa khít), .large]`, cùng cách đo `GeometryReader` + `PreferenceKey`, vẫn kéo lên toàn màn được. Luồng AI, từ điển và panel Dịch giữ `.medium` + `.large`.
- Lúc Thêm, ô chữ gốc tự focus nên bàn phím bật ngay; thường iOS đẩy sheet có nấc cố định lên trên bàn phím. Nếu số đo đầu dính bàn phím, phần đầu sheet ra ngoài khoảng hợp lệ ⇒ dùng số mặc định 56 pt.
- `.claude/rules/translation.md`: ghi đợt 8 của lọc name local (1.3.1162) và nấc vừa khít của chế độ danh sách.
- Chưa build (máy Windows); chưa thử trên máy — nếu bàn phím che nút "Thêm" thì cho riêng lúc Thêm mở toàn màn.

## [1.3.1162] - 2026-11-29

### feat: lọc name local bỏ thêm rác kiểu 第九魂技, 驻岛, 拿去县城 và trả lại tên thật bị luật dính bỏ nhầm như 史莱克监察团, 海鲨斗罗

- Anh Bửu 2026-11-29: "Tôi nghi rác nhiều do mấy rule râu ria của bạn, test tất cả truyện bạn có chỉ dùng model Bert", rồi "Tự quyết định đi, thử python hết lấy kq tốt nhất rồi tích hợp vào app". Repo không có model BERT; model của app là LAC nên đo chế độ "chỉ LAC" (từ LAC gắn tên người / địa danh / tổ chức ≥ 3 lần, không luật phụ) trên 11 truyện: 2.402 name mới so với 1.293 của bản hiện tại. Luật bỏ 706 hàng (đọc tay 280 hàng của 10 truyện: ~70 % rác như 鸣人头, 克莱恩道, 尘心中君亭), thêm 229 hàng (đọc tay 115: ~85 % tên thật như 海神家族, 极星岛, 广平县城). Phần lớn rác còn lại đến từ bước hợp bộ luật; còn luật `glued_fragment` làm mất tên thật kiểu "tên + danh từ chung".
- Năm luật rác (`LocalNameFilterJunkRules`, `LocalNameFilterRules`): R1 `repeat_tail` — hai chữ cuối lặp hai chữ trước (天魂帝国帝国); R2 `ordinal_head` — không phải tên người, mở đầu bằng 第 + chữ số (第九魂技, 第三代差分机); R3 thêm 驻 著 多 vào `PREP_HEAD` (驻岛, 多城市 — anh đã tự chặn 驻城, 著城); R4 thêm 所 vào lượng từ của `count_classifier` (四所学院); R5 L22 `verb_head` hạ ngưỡng "LAC gán đứng riêng" 20 → 5 lần để truyện ngắn không hụt (拿去县城, 拿到县城, 附属家族), L20 giữ 20.
- Hướng A ở `glued_fragment` (`LocalNameFilterLACPipeline.isGlued` + file mới `LocalNameFilterLACPipeline+GlueKeep`, hằng số ở `LocalNameFilterRules+GlueKeep`): A1 thực thể bên trong chính là khoá ≥ 2 chữ của danh sách hậu tố người dùng / hậu tố Nhân danh, đứng cuối cụm sau ≥ 2 chữ ⇒ tên + danh xưng (海鲨|斗罗, 火凤|斗罗); A2 thực thể đứng đầu, cụm LAC xếp Địa danh / Tổ chức, phần sau 2–4 chữ kết thúc bằng chữ đuôi dò 1 chữ hoặc 团 队 营 店 行, không hư từ / chữ số / 第 / lượng từ / chữ chỉ định, không phải từ kiểu động từ ⇒ giữ (史莱克监察团, 星罗皇家学院, 史莱克内院, 罗刹神殿, 德维尔图书馆, 廷根市警察局). Bản nới hơn kéo về rác 原斗罗, 北大陆诸国, 郑氏武馆真传弟子宅院 — đã bỏ.
- Python 11 truyện (danh sách hậu tố / tiền tố của anh): bỏ 11 hàng (đều rác), thêm 22 hàng (~18 tên thật, 4 lưng chừng như 中宫阵旗), 0 name đã có bị mất. Mô phỏng máy truyện Thiết Y Công (từ điển + danh sách chặn + độ dài 2–6 của anh): thêm 青莲剑宗坊市, 北原联军, 极乐宗联军, 天城酒楼, 郑氏武馆护院, không mất hàng nào. 火影大楼 (Naruto) nay là hàng LAC (4 lần) thay cho hàng bộ luật (11 lần), chữ và nghĩa giữ.
- Bản tham chiếu `Docs/Plans/local-name-filter-lac/lacpipe.py` đã vá trước (bản cũ `lacpipe_before_dot8.py`, bản vá `round12_patch_dot8.py`, `round14_patch_glue.py`). `.claude/rules/translation.md`: ghi đợt 8.
- Chưa build (máy Windows); chưa thử trên máy.

## [1.3.1161] - 2026-11-29

### fix: NghiTTS đọc tên Nhật viết hoa như Uzumaki, Kushina, Sasuke theo phiên âm Nhật như vtts và VieNeu thay vì luật tiếng Anh

- Kèm theo lỗi "Uzumaki. Kushina." (phần chung của đợt chuẩn hoá tiền xử lý chữ TTS offline). **Đổi tiếng NghiTTS** khi bật "Phiên âm tiếng Nhật" của NghiTTS (khoá cũ `preprocessorTransliterationEnabled` mặc định bật nên đa số máy đang bật).
- Trước: nhánh tiếng Nhật của NghiTTS (`transliterateToken`) chỉ hỏi bộ chấm điểm `ForeignScriptClassifier`, vốn cố ý nghiêng về tiếng Anh ⇒ tên "Uzumaki", "Kushina", "Sasuke", "Konoha" (1 / 4 điểm) đọc theo luật tiếng Anh. vtts / Siri / Google / tiện ích (`TTSJapaneseTextTransliterator`) và VieNeu đã có luật tên viết hoa từ 1.3.950 / 1.3.1037.
- Nay NghiTTS nhận cùng luật `VieNeuJapaneseNameReader.reads` (hoa đầu, ≥ 4 chữ, cắt hết thành âm tiết romaji, không phải âm tiết Việt, không thuộc 507 từ tiếng Anh giống romaji; gấp ā ī ū ē ō trước). Bước mã hoá Piper hạ chữ thường cả đoạn trước khi duyệt token ⇒ tên được nhận trên chữ còn hoa (`TextPreprocessor.capitalizedJapaneseNames`, mẩu tách ở `-` / `.`) rồi tra theo khoá thường, cho cả token ("Uzumaki") lẫn từng phần của từ nối ("Sasuke-kun"); tên viết hoa ở đâu đó trong đoạn thì mọi chỗ của nó trong đoạn đều đọc kiểu Nhật. Từ điển phiên âm NghiTTS vẫn thắng. Khoá đệm phiên âm thêm tiền tố `n|` (cạnh `e|` `j|` `ō|`) để bản đọc tên không lẫn với bản đọc tiếng Anh của cùng từ viết thường.
- `transliterateToken` dời nguyên văn sang `TextPreprocessor+Transliteration.swift` (thêm luật tên) — `TextPreprocessor.swift` 442 → 391 dòng, baseline hạ theo. Chip gợi ý phiên âm (`TTSPhoneticSuggestionBuilder`) chưa đổi. `.claude/rules/tts.md` cập nhật.
- Chưa biên dịch được tại chỗ (Windows), chưa nghe thử trên máy.

## [1.3.1160] - 2026-11-29

### fix: vtts đọc tên Nhật đã phiên âm trong câu toàn chữ không dấu như Uzumaki. Kushina. bằng tiếng Việt thay vì tiếng Anh

- Anh Bửu: "Uzumaki. Kushina. Câu này đọc sai, ko đọc theo phiên âm nhật" → "Lỗi của vtts nhé". **Đổi tiếng vtts.**
- Nguyên nhân: phiên âm tiếng Nhật đã đổi đúng ("Uzumaki" → "U du ma ki", "Kushina" → "Ku si na"), nhưng runtime C ở chế độ `auto` chọn tiếng **theo câu** (`vtts_text.c` — câu có < 20% từ mang chữ Việt là câu Anh) và trong câu Anh mọi từ Latin trơn đọc bằng G2P tiếng Anh ⇒ câu toàn chữ ASCII "U du ma ki." đọc như tiếng Anh. "Man ghê ki ô" không bị (có ê / ô); câu có dấu ("Kushina mỉm cười") cũng không.
- Cầu nối C của FreeBook (`Vendor/vtts/Sources/CVTTS/bridge/`, runtime gốc không sửa): thêm `vtts_bridge_synthesize_mode` (chế độ `VTTS_BRIDGE_MODE_AUTO` / `VTTS_BRIDGE_MODE_VI` cho **một** lượt — bản sao `opts` theo lượt, handle giữ auto; `VI` = chế độ "vi" của front-end: câu luôn là câu Việt, từ tiếng Anh vẫn đọc tiếng Anh theo từng từ) và `vtts_bridge_chunk_gap_samples` (150 ms như giữa hai chunk). `vtts_bridge_synthesize` / `_cancellable` đi qua hàm mới ở chế độ auto, ra y như cũ. `Scripts/ci/vtts_bridge_smoke.c` thêm ca: auto ra đúng số mẫu như hàm thường, "vi" đọc được "U du ma ki. Ku si na.", mode lạ ⇒ lỗi args, khoảng lặng = 150 ms (CI biên dịch với ASan / UBSan).
- Swift: `VttsLanguageRuns` (`Services/TTS/Vtts/`) tách chữ đã chuẩn bị thành câu **đúng luật tách câu của runtime** (`VietnameseSentenceGate.sentences`); câu runtime coi là câu Anh mà chứa trọn (theo ranh giới từ) một cách đọc app vừa chèn — mọi cách đọc của phiên âm tiếng Nhật, cách đọc từ điển phiên âm vtts chỉ khi toàn âm tiết Việt (mục "Shield" giữ đọc tiếng Anh) — đọc ở chế độ "vi"; câu liền nhau cùng chế độ gộp một lượt. Không có câu nào như vậy ⇒ **một** lượt auto như cũ. `VttsRuntime` chạy các lượt liền nhau trên hàng đợi, giữ thẻ huỷ, nối PCM với đúng khoảng lặng giữa chunk; `VttsEdgeFade` / `VttsLoudness` vẫn áp trên kết quả đã nối, khoá đệm không đổi. `OfflineTTSTextPipeline.Prepared` mang thêm `dictionaryReadings` / `japaneseReadings`. Log đoạn `vi=<số lượt ép>`.
- Thử luật tách bằng bản Python: "U du ma ki. Ku si na." ⇒ một lượt "vi"; "Ku si na mỉm cười. U du ma ki." ⇒ auto + "vi"; "Na ru tô said hi.", "Shield is here." ⇒ một lượt auto. Chưa biên dịch được tại chỗ (Windows, không có trình biên dịch C), chưa nghe thử trên máy. `.claude/rules/tts.md`, `ci-release.md` cập nhật.

## [1.3.1159] - 2026-11-29

### docs: đính chính luật dọn ký hiệu không bỏ email vì @ đã thành a còng trước, chỉ sửa comment

- Đính chính 1.3.1156 (tiêu đề commit đó ghi "bỏ … email" là sai, không amend được ở checkout chung): luật dọn ký hiệu đổi `@` thành "a còng" **trước** regex email nên email không bao giờ bị bỏ — "abc@gmail.com" đọc "abc a còng gmail.com" ở NghiTTS, VieNeu và nay cả vtts. Hành vi cũ, giữ nguyên để không đổi tiếng; có muốn bỏ email cho mọi trình đọc không là câu hỏi cho anh Bửu.
- Chỉ sửa comment (`VietnameseReadingRule.symbolsAndLinks`, `VietnameseTextNormalizer.cleanText`, `OfflineTTSTextProfile.vttsRuntimeReads`) và thân entry 1.3.1156. Không đổi tiếng.

## [1.3.1158] - 2026-11-29

### docs: ghi đường chữ chung của TTS offline và checklist thêm trình đọc mới vào tts.md

- Tài liệu cho đợt chuẩn hoá tiền xử lý chữ TTS offline (1.3.1147–1157). Không đổi code.
- `.claude/rules/tts.md`: đoạn mới "Đường chữ chung của trình đọc offline" — năm bước cố định của `OfflineTTSTextPipeline`, kiểu `Prepared` chỉ pipeline tạo được, luật `VietnameseReadingRule` opt-out + thứ tự, công tắc chung "Chuẩn hóa cách đọc số", ba profile và `runtimeReads` của vtts, luật số La Mã một chữ, **checklist thêm trình đọc offline mới** (profile, `textProfile`, hàng cài đặt, snapshot / fingerprint, bộ câu mẫu đọc thử: "thứ 1", "Thứ 4, ngày 5", "8/1999", "3/11/2002", "Chương IV", "I am Iron Man.", "In 2020, he left.", "50.000đ", "5km", "Kamar-Taj", "Sasuke-kun", "Mangekyō"). Sửa các chỗ còn nhắc lối vào đã gỡ (`preprocessAroundJoinedWords`, `synthesisText`, `normalizeVietnameseText`, `VttsTextFrontend`).
- `.claude/rules/tts-vieneu.md`: đường chữ Nano / Turbo / bộ chọn model đọc lai trỏ về pipeline profile `.vieNeu`.

## [1.3.1157] - 2026-11-29

### feat: công tắc Chuẩn hóa cách đọc số thành công tắc chung ở Cài đặt TTS cho NghiTTS, VieNeu, vtts

- Bước 6 (cuối phần code) của đợt chuẩn hoá tiền xử lý chữ TTS offline (anh Bửu duyệt 29/11): công tắc **"Chuẩn hóa cách đọc số"** thành **một công tắc chung** cho mọi trình đọc offline, giữ khoá cũ `preprocessorNumericNormalizationEnabled` (thiếu = bật).
- Trước đây công tắc nằm ở Cấu hình NghiTTS (`NghiTTSSettingsView`) mà âm thầm điều khiển cả VieNeu, còn vtts thì không theo. Nay hàng dùng chung `TTSNumericNormalizationRow` (`Views/Settings/TTS/`) ở Cài đặt TTS › mục "Tiền Xử Lý Số Rời Rạc" (khi trình đọc chính là NghiTTS / VieNeu / vtts, kèm nút "?" giải thích) và màn Giọng dự phòng (mục "Đọc số"); gỡ khỏi Cấu hình NghiTTS (nút "?" ở đó ghi chỗ mới).
- vtts nay theo công tắc (`OfflineTTSTextProfile.followsNumericToggle` tạm thời đã bỏ): tắt ⇒ bỏ các luật đọc số của app (số thứ tự, La Mã, tháng / năm, khoảng ngày, đơn vị, tiền), runtime C vẫn tự đọc số đếm / ngày / giờ / %. **Đổi tiếng vtts khi công tắc tắt** (trước đó số thứ tự của vtts chạy cả khi tắt).
- `TTSSettingsSnapshot` thêm `vieneuDictionaryEnabled` (công tắc "Áp dụng từ điển phiên âm VieNeu" đổi chữ đưa vào VieNeu mà trước đây thiếu ⇒ bật / tắt rồi đóng Cài đặt vẫn phát tiếng cũ). `numericNormalization` đã có sẵn trong snapshot, một khoá cho cả trình đọc chính lẫn giọng dự phòng nên fingerprint dự phòng không lặp lại (ghi chú ở `TTSOnlineFallbackSettings.fingerprint`).
- Chưa biên dịch được tại chỗ (Windows), chưa thử trên máy.

## [1.3.1156] - 2026-11-29

### feat: vtts bỏ đường dẫn, email và đọc ký hiệu # & @ trong câu tiếng Việt như NghiTTS, VieNeu

- Bước 5f (cuối) của phần vtts nhận luật chung: luật dọn ký hiệu / đường dẫn (`.symbolsAndLinks` ra khỏi `runtimeReads` của profile `.vtts`). **Đổi tiếng vtts.**
- Runtime vtts đánh vần từng chữ URL ("https://…", "www.…") và bỏ qua `#`. Nay trong câu tiếng Việt, như NghiTTS / VieNeu: bỏ URL / www, `#` → "thăng", `&` → "và", `@` → "a còng", bỏ `* ~ \` ^`, `_` → dấu cách.
- **Đính chính** (sau commit): email **không** bị bỏ dù tiêu đề ghi vậy — luật dọn đổi `@` thành "a còng" trước khi tới regex email nên regex đó không bao giờ khớp ("abc@gmail.com" đọc "abc a còng gmail.com"). Đây là hành vi cũ của NghiTTS / VieNeu, giữ nguyên để không đổi tiếng hai trình đọc đó (comment code sửa ở entry kế).
- Chỉ trong câu tiếng Việt: tách câu và chọn tiếng chạy trên chữ **chưa** dọn ⇒ `&` → "và" không kéo câu tiếng Anh sang tiếng Việt. Còn giữ cho runtime: ngoặc / gạch (`…` → `...` sẽ tạo ranh giới câu mới cho runtime) và gộp khoảng trắng.
- Hết bước 5. vtts còn để runtime tự đọc: số đếm, hàng nghìn, thập phân, %, điện thoại, ngày / tháng, ngày đủ, giờ. Chưa biên dịch được tại chỗ (Windows), chưa nghe thử trên máy.

## [1.3.1155] - 2026-11-29

### feat: vtts đọc tiền tệ như 50.000đ, 1.000.000 VND, 5.000 USD trong câu tiếng Việt thay vì đánh vần ký hiệu

- Bước 5e của đợt chuẩn hoá tiền xử lý chữ TTS offline: vtts nhận luật tiền tệ (`.currency` ra khỏi `runtimeReads` của profile `.vtts`). **Đổi tiếng vtts.**
- Runtime vtts đọc số tiền nhưng đánh vần ký hiệu ("50.000đ" → "năm mươi nghìn đê", "VND", "USD"). Nay trong câu tiếng Việt: "50.000đ" → "năm mươi nghìn đồng", "1.000.000 VND" → "một triệu đồng", "$1.000" / "5.000 USD" → "… đô la".
- vtts để runtime tự đọc hàng nghìn (luật bỏ dấu chấm hàng nghìn vẫn nằm trong `runtimeReads`) ⇒ bốn regex tiền (`currencyVND`, `currencyD`, `dollarPrefix`, `dollarSuffix`) nhận thêm số có dấu chấm hàng nghìn, bộ thay bỏ dấu chấm trước khi đọc. Trước đó với chữ chưa bỏ dấu chấm, regex cũ chỉ bắt được nhóm cuối ("50.<000> đồng").
- NghiTTS / VieNeu bỏ dấu chấm ở luật hàng nghìn trước nên không đổi, trừ "0.001đ" (vốn đọc dở). Thử bằng bản Python (cùng chuỗi regex, script so khớp với Swift): 17 câu mẫu, NghiTTS chỉ khác đúng ca "0.001đ". Chưa biên dịch được tại chỗ (Windows), chưa nghe thử trên máy.

## [1.3.1154] - 2026-11-29

### feat: vtts đọc đơn vị đo như 5km, 20kg, 5-10km trong câu tiếng Việt thay vì đánh vần

- Bước 5d của đợt chuẩn hoá tiền xử lý chữ TTS offline: vtts nhận luật đơn vị đo (`.units`, `.unitRangesAndRatios` ra khỏi `runtimeReads` của profile `.vtts`). **Đổi tiếng vtts.**
- Runtime vtts không có bảng đơn vị: chữ sau số bị đánh vần ("5km", "20kg", "3m²"). Nay trong câu tiếng Việt: "5km" → "5 ki-lô-mét", "20 kg" → "20 ki-lô-gam", "5-10km" → "5 đến 10 ki-lô-mét", "3/4kg" → "3 phần 4 ki-lô-gam", "1m70" → "1 mét70"; chữ số giữ nguyên cho runtime đọc số đếm. Bản đọc có gạch nối ("ki-lô-mét", "xăng-ti-mét"): front-end vtts coi `-` là chỗ ngắt nên đọc từng âm tiết; "25°C" → "25 độ C" — runtime đọc chữ C đơn lẻ viết hoa trong câu Việt là "xê", như cách nó tự đọc "°C".
- Khác nhỏ đã tính: "8h30" (giờ — runtime vẫn tự đọc giờ) trong câu Việt nay qua luật đơn vị trước ("8 giờ30") ⇒ đọc "tám giờ ba mươi" như NghiTTS, không còn chữ "phút" của runtime. Câu tiếng Anh để nguyên.
- Chưa biên dịch được tại chỗ (Windows), chưa nghe thử trên máy.

## [1.3.1153] - 2026-11-29

### feat: vtts đọc khoảng ngày 5-7/8 và khoảng năm 1990-2000 có chữ đến trong câu tiếng Việt

- Bước 5c của đợt chuẩn hoá tiền xử lý chữ TTS offline: vtts nhận luật khoảng ngày / khoảng năm (`.dateRanges`, `.yearRanges` ra khỏi `runtimeReads` của profile `.vtts`). **Đổi tiếng vtts.** Hai luật này không có trong danh sách runtime tự đọc (số đếm, ngày / tháng, giờ, %, thập phân, hàng nghìn, điện thoại) nên chuyển theo cùng nguyên tắc "vtts nhận luật chung nó chưa tự đọc"; commit riêng để revert được nếu anh Bửu không muốn.
- Runtime vtts bỏ dấu `-` giữa hai số: "5-7/8" đọc "năm bảy tháng tám", "Từ 5-7/8/2020", "Quý 3-5/2020" lẫn lộn, "1990-2000" mất chữ "đến". Nay trong câu tiếng Việt: "ngày 5-7/8" → "ngày năm đến bảy tháng tám", "5-7/8/2020" → "… năm hai nghìn không trăm hai mươi", "3-5/2020" → "tháng ba đến tháng năm năm …", "1990-2000" → "một nghìn chín trăm chín mươi đến hai nghìn".
- Câu tiếng Anh để nguyên. Chưa biên dịch được tại chỗ (Windows), chưa nghe thử trên máy.

## [1.3.1152] - 2026-11-29

### feat: vtts đọc tháng năm 8/1999 thành tháng tám năm một nghìn chín trăm chín mươi chín trong câu tiếng Việt

- Bước 5b của đợt chuẩn hoá tiền xử lý chữ TTS offline: vtts nhận luật tháng / năm (`.monthYear` ra khỏi `runtimeReads` của profile `.vtts`). **Đổi tiếng vtts.**
- Runtime vtts chỉ nhận ngày / tháng 1–2 chữ số ⇒ "8/1999" đọc "tám một nghìn chín trăm chín mươi chín". Nay trong câu tiếng Việt: "8/1999", "tháng 8/1999" → "tháng tám năm một nghìn chín trăm chín mươi chín". Ngày đủ "3/11/2002", ngày / tháng "5/8", giờ vẫn để runtime tự đọc.
- Regex `monthYear` thêm chặn `(?<![\d/])` để không cắt đuôi "11/2002" của "3/11/2002" (với vtts ngày đủ còn nguyên khi tới luật này). NghiTTS / VieNeu chạy luật ngày đủ trước nên không đổi, trừ ngày sai: "32/8/1999" trước đọc "32/tháng tám năm …", nay để luật số đếm đọc từng số.
- Thử bằng bản Python (cùng chuỗi regex, script so khớp với Swift): 20 câu mẫu, NghiTTS chỉ khác đúng ca "32/8/1999". Chưa biên dịch được tại chỗ (Windows), chưa nghe thử trên máy.

## [1.3.1151] - 2026-11-29

### feat: vtts đọc số La Mã trong câu tiếng Việt như Chương IV, Thế kỷ XXI thay vì đánh vần từng chữ

- Bước 5a của đợt chuẩn hoá tiền xử lý chữ TTS offline (anh Bửu duyệt 29/11): vtts nhận từng luật chung mà runtime C chưa tự đọc, mỗi luật một commit để revert được. **Đổi tiếng vtts.**
- Runtime vtts không biết số La Mã: "Chương IV", "Thế kỷ XXI" bị đánh vần từng chữ. Nay `.romanNumerals` ra khỏi `runtimeReads` của profile `.vtts` ⇒ pipeline đổi số La Mã ra chữ số (cùng luật của NghiTTS / VieNeu, gồm luật một chữ I / V / X chỉ đổi sau Chương, Hồi, Quyển, Phần, Tập…), runtime đọc số đếm tiếng Việt: "Chương IV" → "chương bốn", "Chương I" → "chương một".
- Chỉ trong câu tiếng Việt (`VietnameseSentenceGate`, ngưỡng ≥ 20% từ có chữ Việt như runtime): câu tiếng Anh ("Henry VIII said…", "I am Iron Man.") để nguyên cho runtime đọc tiếng Anh.
- Chạy cả khi tắt "Chuẩn hóa cách đọc số" (như bộ đọc số thứ tự của vtts) tới bước nối công tắc chung. Chưa biên dịch được tại chỗ (Windows), chưa nghe thử trên máy.

## [1.3.1150] - 2026-11-29

### fix: số La Mã một chữ I, V, X chỉ đọc thành số khi đứng sau Chương, Hồi, Quyển, Phần, Tập…, không còn đọc I am thành một am

- Bước 4 của đợt chuẩn hoá tiền xử lý chữ TTS offline — anh Bửu chọn gộp vào đợt này (29/11). **Đổi tiếng NghiTTS / VieNeu** (Nano, Turbo, bộ chọn model đọc lai); vtts chưa áp luật La Mã (bước sau).
- Lỗi: luật số La Mã (`VietnameseReadingRule.romanNumerals`) đổi **mọi** I / V / X đứng riêng thành số ⇒ "I am" đọc "một am", "tia X" → "tia mười", "chữ V" → "chữ năm", "S.H.I.E.L.D" → "S.H.1.E.L.D", "X-Men" → "10-Men".
- Nay số La Mã **một chữ** chỉ đổi khi đứng ngay sau chữ báo thứ tự (không phân biệt hoa thường, bản thân chữ số phải viết hoa): Chương, Hồi, Quyển, Phần, Tập, Kỳ / Kì, Khoá / Khóa, Bài, Mục, Điều, Thế kỷ / kỉ, Thế chiến, Vol (`VietnameseReadingRegex.romanSingleAfterOrdinalWord`). Số **nhiều chữ** (II, IV, XII, XXI…) đổi như cũ ở mọi chỗ ("Vua Louis XIV", "Napoleon III"); L, C, D, M một chữ vốn không đổi (vượt 30).
- Thử bằng bản Python dùng **cùng chuỗi regex** (script so khớp chuỗi Swift / Python): 30 câu mẫu ra đúng — "Chương I: Khởi đầu" → 1, "CHƯƠNG I" → 1, "Thế chiến I, Thế Chiến II" → 1, 2, "Vol. I" → 1, "Mục I.2" → "Mục 1.2", "Chương i" / "Chương L" / "Phầnn I" giữ nguyên.
- Đổi kèm theo (cần anh Bửu xác nhận): "Elizabeth I", "Lần thứ I" nay giữ chữ "I" (trước "Elizabeth một", "thứ nhất") vì "thứ" và tên người không nằm trong danh sách chữ báo thứ tự.
- Chưa biên dịch được tại chỗ (Windows), chưa nghe thử trên máy.

## [1.3.1149] - 2026-11-29

### refactor: engine TTS offline chỉ nhận chữ Prepared của pipeline, LocalTTSEngine bắt buộc khai textProfile, mỗi trình đọc một bản tra từ điển phiên âm

- Bước 3 của đợt chuẩn hoá tiền xử lý chữ TTS offline (anh Bửu duyệt 29/11). **Không đổi tiếng.** Mục tiêu: trình đọc offline mới mà bỏ qua đường chữ chung thì **không biên dịch được**, thay vì lặp lại lỗi tiền xử lý như vtts bỏ sót số thứ tự.
- `OfflineTTSTextPipeline.Prepared` (thay `Output`): `init` là `fileprivate` ⇒ chỉ `OfflineTTSTextPipeline.prepare` tạo được. Engine / runtime offline nay chỉ nhận kiểu này: `PiperEngine` + `ONNXPiperEngine.synthesize` / `synthesizeWithDuration`, `VieNeuTTSEngine.synthesize` (Nano), bộ phiên âm Turbo (`VieNeuTurboTextFrontend.phonemize`), `VttsRuntime.synthesize`. `VttsRuntime.validateModel` (nạp thử giọng nhập) đi thẳng bridge C với câu cố định, không đổi.
- `LocalTTSEngine` thêm yêu cầu **bắt buộc** `textProfile: OfflineTTSTextProfile` — Piper `.nghiTTS`, VieNeu Nano / Turbo / đọc lai `.vieNeu`, vtts `.vtts`; ba service gọi pipeline bằng `textProfile` của chính nó.
- Protocol tra từ điển `OfflineTTSPhoneticLexicon` (công tắc, chụp bảng một lần mỗi lượt gọi, tra theo khoá chuẩn hoá của kho), mỗi trình đọc một bản: `NghiTTSPhoneticLexicon` (hạ chữ thường, thử thêm bản gấp dấu), `VieNeuPhoneticLexicon` (gấp dấu), `VttsPhoneticLexicon` (giữ dấu). Bước 2 của pipeline và bước mã hoá VieNeu dùng chung một bản chụp. Trình đọc mới: viết một bản + thêm case `OfflineTTSTextProfile.DictionaryKind`.
- Chưa biên dịch được tại chỗ (Windows).

## [1.3.1148] - 2026-11-29

### refactor: ba trình đọc offline NghiTTS, VieNeu, vtts đi chung đường chữ OfflineTTSTextPipeline với profile riêng từng trình đọc

- Bước 2 của đợt chuẩn hoá tiền xử lý chữ TTS offline (anh Bửu duyệt 29/11). Ba trình đọc offline đi chung một đường chữ `OfflineTTSTextPipeline` (`Services/TTS/Preprocessing/Pipeline/`), mỗi trình đọc khai chỗ khác nhau ở `OfflineTTSTextProfile` (mọi trường bắt buộc: `language` chỉ Việt / song ngữ, từ điển + phạm vi, tiếng Anh, tiếng Nhật, bước mã hoá cuối, `runtimeReads`, theo công tắc số hay không).
- Các bước cố định: chặn chữ rỗng → từ điển phiên âm trên chữ gốc (cách đọc đi nguyên văn) → mỗi mẩu còn lại: NFC → móc riêng (NghiTTS kana → romaji; vtts phiên âm tiếng Nhật) → mọi `VietnameseReadingRule` trừ `runtimeReads` (song ngữ: chỉ trong câu tiếng Việt, `VietnameseSentenceGate` chép luật tách câu + ngưỡng ≥ 20% chữ ngoài ASCII của runtime vtts) → **bước mã hoá riêng luôn cuối** (`TextPreprocessor.encodeForPiper` của NghiTTS, `VieNeuJapanesePreprocessor.encode` của VieNeu, chữ thường của vtts) → ghép, chặn rỗng lần cuối.
- Chỗ gọi: `PiperTTSService`, `VieNeuTTSService` (Nano), `VieNeuTurboTextFrontend` (Turbo), `VttsTTSService`; bộ chọn model đọc lai VieNeu dùng `OfflineTTSTextPipeline.normalize` (chỉ bước đọc số, đồng bộ — ra y hệt `normalizeVietnameseText` cũ). Gỡ lối vào cũ: `TextPreprocessor.preprocess` / `preprocessAroundJoinedWords` / `normalizeVietnameseText` / `processVietnameseText`, `VieNeuJapanesePreprocessor.synthesisText` / `applyUsingStoredFlags` (nhánh romaji tự động luôn tắt từ 1.3.899 gỡ theo), `VttsTextFrontend`. Từ điển chụp một lần mỗi lượt gọi (VieNeu trước đây lấy bảng hai lần).
- Không đổi tiếng NghiTTS / VieNeu: kana → romaji nay chạy sau NFC — bảng kana tra theo `String` (so khớp chính tắc) nên kết quả như cũ; mẩu chữ quanh từ nối không còn gọi đệ quy cả đường (tách token của mẩu con ra đúng token cũ ⇒ không có từ nối nào khớp lại).
- vtts đổi rất nhỏ (đã tính trước): NFC nay chạy **trước** phiên âm tiếng Nhật; bộ đọc số thứ tự chỉ chạy trong câu tiếng Việt (câu < 20% từ có chữ Việt như "Hello thứ 1 is…" để runtime đọc), không còn chạm cách đọc lấy từ từ điển vtts. Bộ đọc số thứ tự của vtts vẫn chạy cả khi tắt "Chuẩn hóa cách đọc số" (`followsNumericToggle: false`, nối công tắc chung ở bước sau). Các luật khác của vtts nằm trong `runtimeReads` (runtime tự đọc hoặc chưa chuyển) ⇒ chưa đổi.
- Log `🚀 [TextPipeline] <trình đọc>: N từ nối có trong từ điển phiên âm` thay dòng `[Preprocess]` cũ. Baseline dòng `TextPreprocessor.swift` 462 → 442. Thử cổng câu bằng bản Python (6 câu mẫu). Chưa biên dịch được tại chỗ (Windows), chưa nghe thử trên máy.

## [1.3.1147] - 2026-11-29

### refactor: tách bộ đọc số tiếng Việt khỏi TextPreprocessor thành VietnameseTextNormalizer với 19 luật đọc có tên, không đổi tiếng

- Bước 1 của đợt chuẩn hoá tiền xử lý chữ chung cho TTS offline (anh Bửu duyệt 29/11: "chuẩn hoá chung các tts offline đi … để lỡ sau này thêm tts mới không bị lặp lại lỗi tiền xử lý text như vtts"). **Không đổi tiếng.**
- Bộ đọc chữ / số tiếng Việt dời nguyên văn khỏi `TextPreprocessor.swift` (1119 → 462 dòng, baseline `FILE_SIZE_LIMIT` hạ theo) sang thư mục mới `Services/TTS/Preprocessing/Pipeline/`: `VietnameseTextNormalizer` (+`Dates`, `+Units`, `+Currency`, `+Roman`), regex ở `VietnameseReadingRegex` (mẫu dùng chung với bộ phiên âm — `token`, `romaji*`, `emoji`, `allowedChars`, `whitespaceCollapse` — vẫn ở `PreprocessorRegex`).
- `VietnameseReadingRule`: 19 luật có tên, `allCases` là thứ tự áp = thứ tự `processVietnameseText` cũ — dọn ký hiệu / URL, ngoặc / gạch, hàng nghìn, khoảng đơn vị, khoảng năm, khoảng ngày, ngày đủ, tháng / năm, ngày / tháng, giờ, La Mã, tiền, %, điện thoại, thập phân, đơn vị, số thứ tự, số đếm, gộp khoảng trắng. `processDates` cũ tách thành bốn luật liền nhau (cùng thứ tự bên trong) để bước sau cho từng trình đọc bỏ riêng từng luật. Ba luật dọn chữ luôn chạy, 16 luật số theo công tắc "Chuẩn hóa cách đọc số"; cổng "có chữ số" giữ như cũ (La Mã, đơn vị ngoài cổng).
- `TextPreprocessor.processVietnameseText` / `normalizeVietnameseText` còn là lối vào một dòng gọi `VietnameseTextNormalizer.normalize` ⇒ NghiTTS, VieNeu (Nano, Turbo, bộ chọn model lai) không đổi chỗ gọi. Bỏ tham số `unlimitedRoman` và overload `replaceMatches(pattern:)` (không ai gọi).
- Kiểm bằng script so từng hàm với bản cũ ở `HEAD`: 34 hàm / hằng và thân `processDates` khớp từng dòng (chỉ khác `private` và tên enum regex). Chưa biên dịch được tại chỗ (Windows).

## [1.3.1146] - 2026-11-29

### fix: bản dịch lấy cách đọc đầu của chữ nhiều cách đọc trong từ điển Phiên âm, không còn ra hành/hàng ở chữ lạ, tên tác giả và token <hv> <hn>

- Anh Bửu: "Sửa luôn hết" (lỗi riêng Javis báo khi sửa chip Hán Việt ở 1.3.1145). Từ điển Phiên âm có chữ nhiều cách đọc (`行=hành/hàng`) ⇒ đường **dịch** ghép nguyên giá trị nên bản dịch ra "…hành/hàng…" (Reader hiện nguyên, TTS đọc cả dấu "/") ở ba chỗ: chữ lạ không có trong VietPhrase / Name (`TranslateUtils.resolveTokenMeaning`, cả token một chữ lẫn token nhiều chữ), tên tác giả (`translateAuthorHanViet`), token rule `<hv>` / `<hn>` (`QuickTranslationDictionaryToken.hanVietReading` + ứng viên `.hanViet` một chữ).
- Thêm `PhienAmReading.reading(of:in:)` (`Services/Translation/Utils/PhienAmReading.swift`): lấy cách đọc **đầu** (tách `/` `|` `;`, bỏ phần rỗng — "/hàng" ⇒ "hàng"); giá trị không có dấu ngăn trả **nguyên văn** như trước; không có trong bảng / toàn phần rỗng ⇒ chính chữ đó. Ba chỗ trên + chip Hán Việt (`ReaderSelectionCoordinator.hanViet`, thay `LocalNameFilterRules.firstReading` của 1.3.1145) cùng gọi hàm này.
- Chỉ đổi kết quả với chữ có nhiều cách đọc trong file Phiên âm của người dùng; app không kèm sẵn file Phiên âm. Bản dịch đã đệm trước đó có thể còn chữ cũ tới khi cache dịch được làm mới (đổi từ điển / "Làm mới dữ liệu dịch").
- `.claude/rules/translation.md` cập nhật. Chưa biên dịch được tại chỗ (Windows), chưa thử trên máy.

## [1.3.1145] - 2026-11-29

### fix: chip Hán Việt lấy cách đọc đầu của chữ nhiều cách đọc trong từ điển Phiên âm, không còn bị tách ở dấu /

- Anh Bửu: "Xử lý phiên âm khi có / cho phiên âm nhiều nghĩa sai dẫn đến chip hán việt bị tách ra do dấu /" → duyệt plan. Từ điển Phiên âm có chữ nhiều cách đọc (`行=hành/hàng`); `ReaderSelectionCoordinator.hanViet(for:)` ghép nguyên giá trị nên 行走 ra "hành/hàng tẩu", rồi bộ dựng chip (`ReaderView.meaningParts`, cắt mọi chuỗi ở "/") tách thành hai chip sai "hành" và "hàng tẩu"; chế độ HV của panel Dịch còn điền nguyên chuỗi vào ô nghĩa (lưu ra từ hai nghĩa sai).
- `hanViet(for:)` nay lấy **cách đọc đầu** của mỗi chữ (`LocalNameFilterRules.firstReading`: tách `/` `|` `;`, bỏ phần rỗng — "/hàng" ⇒ "hàng"; không có gì ⇒ giữ chữ Hán) ⇒ 行走 = một chip "hành tẩu". `ManageDefinitionsView.makeHanViet` (bản chép) gọi hàm này.
- Áp cho panel Dịch Reader + truyện tranh, màn Sửa / Thêm từ, sheet tra từ trình duyệt (chip "Hán Việt"), màn Quản lý nghĩa.
- Chưa sửa (lỗi riêng, ghi ở `.claude/rules/translation.md`): đường dịch ghép nguyên giá trị Phiên âm cho chữ lạ / tên tác giả / token rule `<hv>` `<hn>` ⇒ bản dịch có thể ra "hành/hàng".
- Chưa biên dịch được tại chỗ (Windows), chưa thử trên máy.

## [1.3.1144] - 2026-11-29

### fix: vtts đọc số thứ tự thứ 1, thứ 4 thành thứ nhất, thứ tư, và mọi trình đọc offline đọc đúng Thứ 4 đứng trước dấu phẩy

- Anh Bửu: "Vtts các chữ như Thứ 1, thứ 4 đọc chưa đúng" → duyệt plan. vtts đưa chữ số thẳng vào runtime C (đọc theo số đếm: "thứ một", "thứ bốn"), không qua bộ đọc số thứ tự của NghiTTS / VieNeu.
- `VttsTTSService`: chạy `VietnameseOrdinalSpeller.apply` trên chữ đã NFC, trước runtime ⇒ "thứ 1" → "thứ nhất", "thứ 4" → "thứ tư", "hạng 1" → "hạng nhất", "lần / chương thứ 1" → "thứ nhất". Áp cả khi vtts là giọng dự phòng. Không qua `normalizeVietnameseText`: runtime tự đọc ngày / giờ / đơn vị.
- `VietnameseOrdinalSpeller`: lookahead `(?![\d,.])` → `(?![\d/:]|[.,]\d)` — dấu `,` / `.` sau số chỉ chặn khi kèm chữ số (số thập phân "1,5", "1.000"). Trước đây "Thứ 4, ngày 5", "đứng thứ 1." đọc sai ở **cả NghiTTS và VieNeu** (Nano, Turbo, bộ chọn model lai đọc chữ đã chuẩn hoá). `/`, `:` chặn hẳn ("thứ 1/4", "1:30" để runtime vtts đọc ngày / giờ).
- Không đổi: "thứ 14", "thứ 21" (đọc "mười bốn", "hai mươi mốt"), "Thứ 2" … "Thứ 7". Thử regex bằng Python: 13 câu mẫu ra đúng.
- `.claude/rules/tts.md` ghi chú. Chưa biên dịch được tại chỗ (Windows), chưa nghe thử trên máy.

## [1.3.1143] - 2026-11-29

### fix: phiên âm tiếng Nhật viết âm kép hàng -o như kyo, ryo thành hai âm tiết để vtts không đánh vần từng chữ

- Anh Bửu: "Xem thử các âm kép tiếng nhật đang phiên âm thế nào" → duyệt plan. Soát bảng `JapaneseTransliterator.romajiToViSyllable` (dùng chung vtts / NghiTTS / Siri / Google / tiện ích; VieNeu có bảng riêng, không đổi): yō-on hàng `-o` ra "kiô", "riô", "niô", "hiô", "miô", "ghiô", "biô", "piô" — "iô" không phải vần tiếng Việt nên vtts (`parse_syl` của runtime C) không nhận làm âm tiết và **đánh vần từng chữ** ("ca i ô"), dính cả "Mangekyō" của 1.3.1136, "Tōkyō", "Kyōto", "Ryōma", "Hyōga".
- Hàng `-o` nay viết hai âm tiết như cách phiên âm tiếng Việt quen dùng (Tô-ki-ô, Ki-ô-tô): kyo → "ki ô", ryo → "ri ô"…; hàng `-a` / `-u` ("kia", "kiu") giữ một âm tiết.
- `appendingFinal`: gắn âm cuối ("n", bán nguyên âm "i", phụ âm sokuon) vào vần "ia" / "iu" của yō-on thì tách nguyên âm cuối ra trước ("nyan" → "ni an", "kyun" → "ki un"), vì "nian", "kiun" cũng bị vtts đánh vần. "gia" / "giu" (`ja` / `ju`) không tách.
- Mô phỏng bằng Python bảng thật: Mangekyō → "man ghê ki ô", Tōkyō → "tô ki ô", Kyōto → "ki ô tô", Ryōma → "ri ô ma", Myōjin → "mi ô gin"; không đổi: Ryūjin "riu gin", Hokkaido "hôc kai đô", gyūdon "ghiu đôn", Byakugan "bia ku gan", Sakura, Naruto, senpai.
- Chưa biên dịch được tại chỗ (Windows), chưa nghe thử trên máy.

## [1.3.1142] - 2026-11-28

### feat: mở lại gói tạm của lọc name local thì bỏ tích hết và chỉ tích name chưa có trong Name hoặc VP

- Anh Bửu 2026-11-28: "mỗi lần vào danh sách duyệt hãy bỏ tick và chỉ tick lại các name chưa có trong vp/name riêng chung". Lúc vừa lọc xong app vốn đã làm vậy; nhưng mở lại một gói tạm từ Lịch sử lọc (hoặc bấm ‹ rồi vào lại) thì ô tích giữ y như lúc đóng — name anh đã lưu vào Name sau lần lọc đó vẫn còn tích, nên bấm Lưu / Xuất file là lấy cả name đã có.
- Nay `LocalNameFilterSession.openDraft` đặt lại ô tích trước khi hiện màn duyệt (`resettingSelection`, `LocalNameFilterSession+Drafts`): tích mọi name rồi cho `AIBookDataInspector.decorateExtractedNames` bỏ tích và gắn lại badge NE / VP cho name đã có trong Name hoặc VP (riêng truyện, Chung, gốc) — cùng một luật với lúc vừa lọc xong. Name chưa có trong từ điển được tích lại dù lần trước anh đã bỏ tích. Danh sách, nghĩa đã sửa và loại của gói vẫn giữ nguyên.
- Tra từ điển chạy ngoài main nên `openDraft` thành `async`; `openDraftFromHistory` gọi trong `Task`. Tra xong mà phiên đã rời bước chọn thì thôi.
- `.claude/rules/translation.md`: ghi luật mới ở đoạn gói tạm.
- Chưa build (máy Windows); chưa thử trên máy.

## [1.3.1141] - 2026-11-28

### fix: lọc name local không còn nhận tên người kèm hư từ đứng sau như 穆宣和 là một tên

- Anh Bửu gửi file xuất màn duyệt ở bản 1.3.1139 (truyện Thiết Y Công, 921 dòng = 95 name mới + 826 đã có). Đối chiếu với bản Python mô phỏng máy: khớp — 20 tên "…冥将" ra đúng "… Minh Tướng", các tên từng bị bỏ nhầm (江明月, 柯大力, 田悠悠, 叶瞻, 大力盟, 裴问心) đã có mặt, 临州城 / 东城区 / 老柯 thành "đã có", và 29 cụm của danh sách "Không phải name" không còn hiện sau khi anh nhập lại file (chức năng Nhập file của 1.3.1138 chạy được). Khác biệt còn lại đều do máy có nhiều chương hơn file thử.
- File đó lộ một lỗi của luật hư từ nới ở 1.3.1139: 穆宣和 (= 穆宣 + "và") được giữ vì 和 nằm trong 9 chữ được phép ở tên "họ + tên" 2–3 chữ. Sửa ở `LocalNameFilterLACPipeline.hasFunctionChar`: chữ được phép đứng ở **cuối** cụm 3 chữ không còn được miễn khi hai chữ đầu đã là một thực thể LAC xuất hiện ít nhất bằng chính cụm đó (và đủ "Ít nhất N lần") — khi ấy chữ cuối là hư từ đứng sau tên. 石良才 (24 lần, 石良 chỉ 17 lần) vẫn giữ.
- Bản Python tham chiếu (`lacpipe.py`, khối "Đợt 7") sửa trước; chạy 11 truyện: không hàng nào đổi (file thử chỉ có 穆宣和 một lần nên vốn dưới ngưỡng).
- Rác còn lại trong 95 name mới của file anh gửi: 麾下宗门, 幽碧, 锻岳锤 và vài cụm lưng chừng (祖地俊彦榜, 黄泉地火, 极乐宗府库) — chưa có luật tách được khỏi tên thật.
- `.claude/rules/translation.md`: ghi kết quả kiểm trên máy và đợt 7.
- Chưa build (máy Windows); bản sửa này chưa thử trên máy.

## [1.3.1140] - 2026-11-28

### feat: lọc name local thêm đuôi 堡 vào bộ dò và bỏ cụm kiểu 张开巨口 bị nhận là tên người

- Hai việc nhỏ còn lại của đợt soát "đủ name / hết rác", đều đo trước trên bản Python tham chiếu (11 truyện): thêm 3 hàng (寒冰堡 39 lần, 霜狼古堡, 枫丘城堡), mất 1 hàng (张开巨口 — rác), không name đã có nào bị bỏ.
- Đuôi 堡 = "bảo" (địa danh) vào file gốc `NameFilterSuffixes.txt` (bộ dò cố định của cách A) ⇒ bộ luật sinh được ứng viên "X堡" và luật "từ thường + hậu tố dò" của phía LAC giữ được 寒冰堡 (trước bị `dict_common_head` bỏ vì 寒冰 là từ thường). Danh sách hậu tố của người dùng tự có thêm mục này (mục gốc mới), sửa / xoá được như mọi mục gốc.
- L20 `common_phrase` (`LocalNameFilterJunkRules`): trước chỉ áp cho Nhân danh không mở đầu bằng họ; nay áp cả cho name mở đầu bằng họ khi từ thường đầu tiên của phép phủ là động từ / giới từ… theo LAC (LAC gán đứng riêng ≥ 20 lần, ≥ 60 % nhãn `VERBISH`, chưa từng là thực thể — `isVerbishWord`, tách ra dùng chung với L22 `verb_head`). 张开巨口 (张 là họ, 张开 = "mở ra") bị bỏ; 通天蛤蟆, 金刚巨虎 giữ.
- Đã đo và không làm vì bắt nhầm / kéo về name ghép: giữ "thực thể + cụm chung có hậu tố" ở `glued_fragment` (临济城城卫总司, 郑氏武馆真传弟子宅院 quay lại), bỏ "từ kiểu động từ + danh xưng" (nhầm 离乱天君, 无量天君), thêm đuôi 大道 (truyện tu tiên dùng 大道 cho "đại đạo").
- `.claude/rules/translation.md`: ghi đợt 6, sửa số mục của file hậu tố gốc.
- Chưa build (máy Windows); chưa thử trên máy. Số đo là của bản Python tham chiếu, không phải của app.

## [1.3.1139] - 2026-11-28

### feat: lọc name local trả lại tên thật bị các luật lọc cũ bỏ nhầm như 江明月, 柯大力, 云梦商会, 史莱克城

- Soát "đủ name" trên bản Python tham chiếu: ghi lý do bỏ của mọi thực thể LAC ở bước lọc rồi xem các thực thể có số lần cao trên 11 truyện. Các luật lọc cũ đang bỏ nhầm nhiều tên thật: 江明月 (642 lần), 柯大力 (631 lần), 于斯年 (124), 云梦商会 (124), 大力盟 (87), 史莱克城 (83), 裴问心 (66), 叶瞻 (109), 老尼尔 (182). Hai tên đầu cũng vắng trong file anh Bửu xuất từ màn duyệt. Sửa ở `LocalNameFilterLACPipeline` (chỉ đường có model LAC), chép đúng khối "Đợt 5" của `lacpipe.py`.
- `dict_common_given` (họ + từ thường 2 chữ): không áp khi phần sau họ là hậu tố Nhân danh của danh sách (陈真传, 徐学长, 袁峰主 là họ + danh xưng), và chỉ bỏ khi LAC tách phần sau họ thành từ thường đứng riêng ≥ 3 × số lần của cụm. 江明月, 柯大力, 田悠悠, 钟万里, 蔺如风 giữ; 王余孽, 何强横, 王三家 vẫn bỏ.
- `dict_common_head` (đầu 2 chữ là từ thường): không áp cho cụm có hậu tố dò xuất hiện ≥ 5 lần — từ thường + hậu tố là name (大力盟, 如意坊, 九宝阁, 神龙城, 浩然峰, 铁衣镇, 易筋丹). 倘若镇, 温柔乡 (3 lần) vẫn bỏ.
- `function_char`: không tính 会 ở cuối cụm ≥ 3 chữ (云梦商会, 黑夜女神教会, 冒险家协会), 哈 khi không có 哈哈 (哈迪伯爵, 哈布拉), 地 không ở cuối (遁地兽, 大地母神教会); Nhân danh 2–3 chữ mở đầu bằng họ đơn được chứa 和 连 才 问 有 于 向 能 自 (于斯年, 裴问心, 石良才, 徐天和, 林有余).
- `glued_fragment`: giữ thực thể + đúng một chữ thân tộc ở cuối (林戎兄); thực thể + đúng một chữ đuôi dò ở cuối khi cụm không dính chữ ngay sau ≥ 90 % số lần (史莱克城, 雁平县, 广平县 giữ; 临济城镇 = 临济城 + 镇魔司 vẫn bỏ); 小 / 老 / 阿 + thực thể (小炽翎).
- Mảnh (`fragment`): tên mở đầu bằng họ đơn đứng ở cuối một cụm dài hơn, sau một phần ≥ 2 chữ không phải họ (剑圣|叶瞻, 七爷|范无救) không còn bị coi là mảnh của cụm đó — khi LAC gắn nó là thực thể nhiều hơn nhãn thường và nó không kết thúc bằng 儿 / 子 (成神, 孙儿 không được miễn).
- Từ thường (`dict_common_word`): nghĩa VP đầu viết thường nhưng có từ viết hoa ở giữa ⇒ coi là đã có (老尼尔 = "lão Neil", 临州城 = "thành Lâm Châu", 东城区 — `LocalNameFilterDictionaries.hasInnerCapital`); Nhân danh = họ + hậu tố Nhân danh ≥ 2 chữ của danh sách không bị bỏ vì VP ghi cả cụm viết thường (武师兄).
- Luật rác thêm `count_great`: tổ chức mở đầu bằng chữ số + 大 (七大教会, 八大宗门); tên nhóm người / địa danh (八大天君, 四大圣岛) không tính.
- Số đo trên bản Python (11 truyện, so với 1.3.1137): mất 2 hàng (七大教会, 八大宗门 — rác), thêm 107 hàng; đọc từng hàng thêm: phần lớn là tên thật, còn vài cụm chưa rõ (金魔鸟, 祖地俊彦榜, 黄泉地火). Mô phỏng máy anh (coi 815 name anh đã lưu là đã có): thêm 50 name, trong đó 江明月, 柯大力, 田悠悠, 叶瞻, 大力盟, 裴问心.
- Còn bỏ nhầm, chưa có cách: VP ghi hẳn nghĩa thường cho tên (林三, 苏勒), đuôi không có trong bộ dò (寒冰堡), "họ + 上人" ít lần.
- `.claude/rules/translation.md`: ghi đợt 5 và cách soát.
- Chưa build (máy Windows); chưa thử trên máy. Số đo là của bản Python tham chiếu, không phải của app.

## [1.3.1138] - 2026-11-28

### feat: màn Hậu tố, Tiền tố và Không phải name của lọc name local nhập được danh sách từ file

- Anh Bửu hỏi "sao làm xuất rồi mà không làm nhập" và duyệt plan 2026-11-28: ngăn kéo `…` của ba màn danh sách (Hậu tố, Tiền tố — `LocalNameFilterSuffixListView`; Không phải name — `LocalNameFilterBlocklistView`) có thêm hàng "Nhập file" ngay trên "Xuất file". Chọn file trước, rồi popup ba cách nhập kèm tên file (`.dataImportFilePicker` có sẵn), nhập vào danh sách của chip phạm vi đang chọn (Chung / Riêng truyện); tiêu đề popup ghi rõ đích khi màn có hai phạm vi.
- Định dạng = đúng thứ "Xuất file" ghi nên file app tự xuất nhập lại được: hậu tố / tiền tố mỗi dòng `chữ Hán=nghĩa|loại|vị trí[|off]` (đọc + kiểm bằng `LocalNameFilterSuffixListParser`, cờ `|off` đọc được nhưng bỏ qua), Không phải name mỗi dòng một cụm (`LocalNameFilterBlocklistStore.formatError`); dòng trống, dòng `#`, BOM đầu file bỏ qua; dòng sai bị bỏ và đếm. File không có dòng hợp lệ nào ⇒ báo lỗi, không ghi gì.
- Ba chế độ:
  - Gộp: khoá đã có thì đè nghĩa / loại / vị trí (chỉ tính "cập nhật" khi thực sự khác), khoá mới thì thêm; ở Hậu tố / Tiền tố Chung mục gốc đã xoá mà file có thì hiện lại. Không phải name: cụm đã có giữ nguyên.
  - Chỉ thêm key mới: khoá / cụm đã có giữ nguyên; ở Hậu tố / Tiền tố Chung mục gốc đã xoá trên máy cũng coi là đã có (như Danh sách họ).
  - Thay thế toàn bộ: danh sách thành đúng nội dung file. Hậu tố / Tiền tố Chung (file gốc + lớp sửa đổi): mục gốc vắng trong file vào `removed`, mục trùng y bản gốc không ghi vào `entries` (`LocalNameFilterSuffixOverrides.importLines`). Riêng truyện: thay cả danh sách của truyện. Không phải name: thay cả danh sách, cụm vốn có giữ ngày thêm cũ.
  - Không phải name vượt trần 5.000 cụm sau khi nhập ⇒ báo lỗi, không nhập một phần.
- Tầng Service: `LocalNameFilterListImport` (file mới — kiểu kết quả `Outcome` / `Failure`, đọc file, phép trộn thuần) + `LocalNameFilterAffixListStore+Import`, `LocalNameFilterBookAffixStore+Import`, `LocalNameFilterBlocklistStore+Import`, `LocalNameFilterBookBlocklistStore+Import` (file mới). Mỗi lần nhập ghi `UserDefaults` đúng một lần; store riêng truyện đọc – trộn – ghi dưới `lock` của nó; kết quả trùng y dữ liệu cũ thì không ghi. Vài hàm đọc / ghi nội bộ của bốn store bỏ `private` để file `+Import` dùng.
- Nhập xong màn đọc lại danh sách, toast "Đã nhập: thêm X, cập nhật Y" (thêm ", bỏ N … cũ" khi thay thế, ", bỏ qua Z dòng lỗi" khi có dòng sai; Không phải name không có "cập nhật"); lỗi ⇒ toast lỗi + log `❌ [LọcName]`. Không dọn cache dịch (các danh sách này không vào bộ dịch).
- `.claude/rules/translation.md`: ghi Nhập file; sửa số bản của đợt 4 thành 1.3.1137.
- Chưa build (máy Windows); chưa thử trên máy.

## [1.3.1137] - 2026-11-28

### feat: lọc name local nối lại tên bị LAC cắt cụt, trả lại tên chính bị bỏ nhầm và thêm bảy luật rác theo ngữ cảnh

- Làm sau khi anh Bửu gửi file xuất màn duyệt trên máy (925 dòng) và dặn "phải đảm bảo thuật toán hết rác thì mới tích hợp vào app". Đo trước trên bản tham chiếu Python: coi 815 name anh đã lưu là "đã có" thì Python tái hiện 107 / 110 name mới và đủ 815 name đã lưu của file ⇒ app đang chạy đúng như bản tham chiếu; rác trong 110 name mới chia ba nhóm (LAC cắt cụt, mảnh của name dài hơn, cụm chung chung).
- Nối cụm LAC cắt cụt (`LocalNameFilterLACPipeline+Bound`, file mới; `LocalNameFilterTextCounter.neighbors` đếm chữ Hán đứng ngay trước / sau mỗi lần xuất hiện): cụm sắp thành hàng (chưa có, toàn chữ Hán dải bộ luật, không nằm trong "Không phải name") mà một chữ đứng cạnh ≥ 90 % số lần (cụm ≥ 3 lần) ⇒ nối chữ đó, tối đa 3 chữ mỗi phía. Bên phải chỉ cho Nhân danh (寒尸冥 → 寒尸冥将, 赤瑶 → 赤瑶蚊), bên trái cho mọi nhóm (情谷 → 问情谷, 波特王国 → 费内波特王国).
  - Dừng nối: chữ dính là họ (五鬼老三|范…); ≥ 1/3 số lần dính là một hậu tố ≥ 2 chữ của danh sách bắt đầu ngay sau (穷朔|洞主) hoặc một danh xưng ≥ 2 chữ kết thúc ngay trước (老怪|卞琦); chữ dính + chữ dính kế là một từ của từ điển (无餍|真身, 魁首|厉辉); bên trái còn dừng ở hư từ / chữ thân tộc.
  - Bỏ cả cụm (`bound_glued`): dính hư từ mà cặp "chữ cuối + hư từ" không có trong từ điển và không phải danh xưng suy ra (宝剑锋|从, 艺多|不); lộ tên người mở đầu bằng họ vắt qua chỗ nối (天机阁主|姬长发); lộ thực thể vắt qua chỗ nối bên trái mà phần còn lại không phải hậu tố (熊妖|撼山妖尊, 镇北侯|潘凤 — 考伊姆|公司 thì giữ).
  - Danh xưng suy ra: cặp "chữ cuối + chữ dính" lặp ở ≥ 3 thực thể Nhân danh chưa có (冥将) ⇒ nối dù chữ dính là hư từ.
  - Cụm nối xong: đã là thực thể khác ⇒ `bound_merged`; là từ thường ⇒ `dict_common_word` (洗耳恭 → 洗耳恭听, 梁小丑 → 跳梁小丑); dính thực thể mạnh ⇒ `glued_fragment`. Loại của cụm nối tính bằng số đếm nhãn của cụm gốc (`kind(of:…statsOf:)`).
  - Nghĩa: nối đúng một chữ bên phải mà cặp "chữ cuối + chữ nối" có trong từ điển ⇒ cặp đó là danh xưng của riêng hàng này (`Row.dictionaryTitle`, `LocalNameFilterMeaningBuilder.meaning(…dictionaryTitle:)`) — 寒尸冥将 ra "Hàn Thi Minh Tướng" thay vì "Hàn Thi Minh Tương". `LocalNameFilterMeaningComposer` nhận ra danh xưng đó ở lần ghép lại bằng nghĩa máy lần trước.
- `dict_common_head` (K): "đầu 2 chữ là từ thường đứng riêng nhiều hơn hẳn" nay chỉ tính phần đầu không nằm trong thực thể 3 chữ nào mở đầu bằng nó. Trước đó 沈清瑶 (1.000 lần), 沈清霜 (768 lần), 沈清璇, 铁龙娘 (84 lần), 南城区, 王廷焕 bị bỏ khi chưa lưu name, vì VP có 沈清 = "trầm thanh" và mọi lần 沈清 đều nằm trong 沈清瑶 / 沈清霜.
- Bảy luật rác theo ngữ cảnh (`LocalNameFilterJunkRules.contextReason`, sau L24, chỉ name chưa có, chỉ đường có model LAC): `count_classifier` (chữ số + lượng từ 尊 位 名 个 座 ở đầu: 三尊诡物天尊), `jianghu_tail` (kết thúc bằng 江湖: 武者江湖, 陈诚江湖), `double_suffix` (hai chữ cuối là cùng một chữ đuôi: 紫府府), `small_generic` (địa danh / tổ chức = từ thường + 小 + đuôi 1 chữ: 黑色小湖), `prep_common` (1 chữ giới từ + từ thường: 朝城门, 朝山崖; `PREP_HEAD` thêm 必 ⇒ 必教), `fragment_multi` (≥ 90 % số lần chữ đứng ngay trước + cụm là name đã có hoặc là đuôi của một hàng: 元大陆 ⊂ 天元大陆 + 混元大陆, 山镇 ⊂ 珩琅山镇 + 罗山镇 + 鹤山镇), `demo_left` (địa danh / tổ chức ≥ 60 % số lần đứng ngay sau chữ chỉ định / chữ số: 这方天界, 一方大陆).
- Số đo trên bản Python (11 truyện, so với 1.3.1134): mất 73 hàng, thêm 44 hàng — phần lớn là cụm được nối cho đủ và tên được trả lại; name đã có không bị luật mới bỏ (luật chỉ xét name chưa có; đo thử trên name đã có: `fragment_multi` trúng 剑阁, 爱罗 — đều là mảnh của 洗剑阁, 我爱罗 —, `demo_left` trúng 成都). Danh sách "Không phải name" 137 cụm của anh: 43 / 81 (trước 32). Trên 110 name mới của file anh xuất: 19 tên được nối đủ, 21 cụm rác bị bỏ; rác còn lại là 19 cụm đều nằm trong danh sách chặn của anh (lúc anh lọc, danh sách chặn trên máy không còn các cụm đó) và 麾下宗门, 广派.
- Đã thử và gạt vì nhầm tên thật: nối trái vô điều kiện (厉辉 → 魁首厉辉), bỏ điều kiện họ của L20 (通天蛤蟆), "X小 + đuôi" không xét từ thường (莫尔斯小镇), danh xưng vắt qua cuối cho địa danh (清微洞|主).
- `.claude/rules/translation.md`: ghi đợt 4 và cách đo bằng file xuất của anh.
- Chưa build (máy Windows); chưa thử trên máy. Số đo là của bản Python tham chiếu, không phải của app.

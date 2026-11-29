import Foundation

/// Trình đọc offline khai **chỗ khác nhau** của nó với đường chữ chung `OfflineTTSTextPipeline`. Mọi trường bắt buộc, không
/// có giá trị mặc định: trình đọc mới phải tự trả lời từng câu (đọc song ngữ không? từ điển nào? tiếng Anh / Nhật đọc ra
/// sao? runtime tự đọc luật số nào?) thay vì vô tình thừa hưởng cách của trình đọc khác.
///
/// Phần **chung** — từ điển trên chữ gốc, NFC, dọn chữ, mọi `VietnameseReadingRule` — không khai ở đây: nó luôn chạy, trừ
/// luật nằm trong `runtimeReads`.
struct OfflineTTSTextProfile: Sendable {
    enum Language: Sendable {
        /// Engine chỉ đọc tiếng Việt ⇒ mọi thứ phải thành chữ Việt trước khi vào engine.
        case vietnameseOnly
        /// Engine tự chọn tiếng theo câu (vtts) ⇒ luật tiếng Việt chỉ chạy trong câu tiếng Việt (`VietnameseSentenceGate`),
        /// câu tiếng Anh ("In 2020, …") để nguyên cho runtime đọc tiếng Anh.
        case bilingual
    }

    /// Từ điển phiên âm của trình đọc — mỗi trình đọc một kho, khoá chuẩn hoá khác nhau.
    enum DictionaryKind: Sendable {
        /// `TextPreprocessor.wordMap` (`non-vietnamese-words.plist`, ~30k mục), công tắc `preprocessorDictionaryReplacementEnabled`.
        case nghiTTS
        /// `VieNeuJapaneseDictionary`, công tắc `vieneuDictionaryEnabled` (mặc định tắt).
        case vieNeu
        /// `VttsPhoneticDictionary` (khoá giữ dấu), công tắc `vttsDictionaryEnabled`.
        case vtts
    }

    enum DictionaryScope: Sendable {
        /// Chỉ từ **có nối** (`Kamar-Taj`, `S.H.I.E.L.D`) tra trên chữ gốc; từ thường do bước mã hoá của engine tự tra
        /// (NghiTTS 4 từ có sentinel, VieNeu từng token) — đừng đổi sang `.allWords`: đổi hành vi của ~30k mục NghiTTS.
        case joinedWords
        /// Mọi token **từ** của `TTSReplacementTokenizer` tra trên chữ gốc, cách đọc đi nguyên văn (vtts).
        case allWords
    }

    struct DictionarySpec: Sendable {
        let kind: DictionaryKind
        let scope: DictionaryScope
    }

    enum English: Sendable {
        /// Từ tiếng Anh → âm Việt bằng espeak IPA trong bước mã hoá (NghiTTS, công tắc "Phiên âm tiếng Anh").
        case transliterate
        /// Runtime tự đọc tiếng Anh (vtts: từ điển VLEX) — giữ nguyên chữ.
        case native
        /// Không có đường tiếng Anh (VieNeu — ràng buộc cứng: vocab không có IPA espeak).
        case none
    }

    enum Japanese: Sendable {
        /// NghiTTS: kana → romaji trước bước đọc số, romaji → âm Việt trong bước mã hoá.
        case nghi
        /// VieNeu: tên kiểu Nhật viết hoa → phiên âm sea-g2p bọc PUA trong bước mã hoá.
        case vieNeuNames
        /// Engine đọc chữ (vtts): `TTSJapaneseTextTransliterator` đổi romaji / kana thành âm tiết Việt trước bước đọc số.
        case spelling
    }

    /// Bước mã hoá riêng của engine — **luôn đứng cuối**: không bước chung nào chạy sau nó (`allowedChars` của NghiTTS
    /// xoá ký tự PUA của VieNeu, bước dọn chữ sẽ làm hỏng sentinel…).
    enum Encoding: Sendable {
        /// NghiTTS: bỏ emoji / ký tự lạ, hạ chữ thường, viết tắt + từ điển 4 từ (sentinel `\u{FEFF}`), phiên âm từng
        /// token Anh / Nhật, gỡ sentinel (`TextPreprocessor.encodeForPiper`).
        case piperPhonemes
        /// VieNeu: gấp macron, từ điển theo token, tên Nhật → phiên âm bọc `\u{E000}…\u{E001}` cho sea-g2p
        /// (`VieNeuJapanesePreprocessor.encode`).
        case vieNeuRawPhonemes
        /// Chữ thường, runtime tự lo phần còn lại (vtts).
        case plainText
    }

    /// `TTSManager.tool` của trình đọc — khoá công tắc "Phiên âm tiếng Nhật" và log.
    let tool: String
    let language: Language
    let dictionary: DictionarySpec
    let english: English
    let japanese: Japanese
    let encoding: Encoding
    /// Luật **runtime của engine tự đọc** ⇒ pipeline bỏ qua. Mỗi luật phải có lý do ở chỗ khai. Luật mới thêm vào
    /// `VietnameseReadingRule` tự áp cho trình đọc này cho tới khi được liệt kê ở đây.
    let runtimeReads: Set<VietnameseReadingRule>
    /// Luật đọc số theo công tắc "Chuẩn hóa cách đọc số" (`preprocessorNumericNormalizationEnabled`). `false` ⇒ luôn chạy.
    let followsNumericToggle: Bool
}

extension OfflineTTSTextProfile {
    /// NghiTTS (Piper + espeak): chỉ tiếng Việt, tiếng Anh / Nhật phiên âm ra âm Việt.
    static let nghiTTS = OfflineTTSTextProfile(
        tool: TTSJapaneseTransliterationSettings.nghiTool,
        language: .vietnameseOnly,
        dictionary: DictionarySpec(kind: .nghiTTS, scope: .joinedWords),
        english: .transliterate,
        japanese: .nghi,
        encoding: .piperPhonemes,
        runtimeReads: [],
        followsNumericToggle: true
    )

    /// VieNeu Nano + Turbo (cùng đường chữ, khác model): chỉ tiếng Việt, `sea_g2p.bin` không có chữ số nào.
    static let vieNeu = OfflineTTSTextProfile(
        tool: TTSJapaneseTransliterationSettings.vieNeuTool,
        language: .vietnameseOnly,
        dictionary: DictionarySpec(kind: .vieNeu, scope: .joinedWords),
        english: .none,
        japanese: .vieNeuNames,
        encoding: .vieNeuRawPhonemes,
        runtimeReads: [],
        followsNumericToggle: true
    )

    /// vtts Việt–Anh: runtime C (`vtts_text.c`) tự chọn tiếng theo câu, tự đọc số đếm / ngày / giờ / % / thập phân.
    static let vtts = OfflineTTSTextProfile(
        tool: TTSJapaneseTransliterationSettings.vttsTool,
        language: .bilingual,
        dictionary: DictionarySpec(kind: .vtts, scope: .allWords),
        english: .native,
        japanese: .spelling,
        encoding: .plainText,
        runtimeReads: vttsRuntimeReads,
        // Bộ đọc số thứ tự (1.3.1144) chạy cả khi công tắc tắt; nối công tắc chung ở bước công tắc dùng chung.
        followsNumericToggle: false
    )

    /// Luật runtime vtts tự đọc (hoặc chưa chuyển sang Swift — từng luật một, để revert được):
    private static let vttsRuntimeReads: Set<VietnameseReadingRule> = [
        // Dọn chữ giữ cho runtime: `…` → `...` tạo ranh giới câu mới (runtime tách câu ở `.` + khoảng trắng), `—` là ký
        // tự mép từ của runtime còn `-` thì không; runtime tự đổi `…` / `–` `—` và tự cắt khoảng trắng.
        .quotesAndDashes, .whitespace,
        // Runtime đọc số tiếng Việt trong câu Việt, tiếng Anh trong câu Anh ("In 2020") ⇒ để nguyên chữ số.
        .thousandsSeparator, .cardinals, .decimals, .percentages, .phoneNumbers,
        // Ngày d/m(/yyyy) và giờ: runtime tự đọc (`vtts_text.c` ~719, ~738).
        .fullDates, .dayMonth, .times,
        // `.romanNumerals` đã chuyển: runtime không biết số La Mã ("Chương IV" bị đánh vần); Swift đổi ra chữ số,
        // runtime đọc số đếm. Chỉ trong câu tiếng Việt ("Henry VIII said" để nguyên).
        // `.monthYear` đã chuyển: runtime chỉ nhận ngày / tháng 1–2 chữ số ⇒ "8/1999" đọc "tám một nghìn…".
        // `.dateRanges`, `.yearRanges` đã chuyển: runtime bỏ `-` giữa hai số ⇒ "5-7/8" đọc "năm bảy tháng tám",
        // "1990-2000" mất chữ "đến".
        // `.unitRangesAndRatios`, `.units` đã chuyển: runtime không biết đơn vị (đánh vần "km" của "5km"). Chữ số giữ nguyên
        // cho runtime đọc; bản đọc có gạch nối ("ki-lô-mét") — runtime coi `-` là chỗ ngắt, "độ C" đọc "độ xê".
        // `.currency` đã chuyển: runtime đánh vần "đ" / "VND" ("50.000đ"); regex tiền nhận cả số có dấu chấm hàng nghìn.
        // `.symbolsAndLinks` đã chuyển: runtime đánh vần từng chữ URL / email, bỏ qua `#`. Chỉ trong câu tiếng Việt
        // (tách câu chạy trên chữ chưa dọn) ⇒ `&` → "và" không đổi được tiếng của câu tiếng Anh.
    ]
}

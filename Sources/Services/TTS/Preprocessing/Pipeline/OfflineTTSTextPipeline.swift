import Foundation

/// Đường chữ **chung** của mọi trình đọc offline (NghiTTS, VieNeu Nano / Turbo, vtts): chữ một đoạn (đã qua thay thế từ
/// TTS) ⇒ chữ đưa vào engine. Trình đọc chỉ khai chỗ khác nhau ở `OfflineTTSTextProfile`; thứ tự các bước cố định ở đây
/// để trình đọc mới không lặp lại lỗi bỏ sót luật đọc số (vtts từng đọc "thứ 1" là "thứ một" vì đưa chữ số thẳng vào
/// runtime).
///
/// ## Các bước
/// 1. Chữ rỗng / chỉ khoảng trắng ⇒ rỗng.
/// 2. **Từ điển phiên âm trên chữ gốc** (`+Dictionary`): cách đọc lấy từ từ điển đi **nguyên văn** — các bước sau không đụng.
///    Ngoại lệ ViPocket (`Encoding.viPocketText`): cách đọc vẫn qua bước mã hoá của engine (gỡ gạch nối âm tiết Việt,
///    đơn vị công nghệ, sound-tag) và chữ số trong cách đọc được chuẩn hoá số — để nguyên văn thì tokenizer ViPocket
///    bỏ cả token có gạch nối / chữ số, cách đọc người dùng thêm không bao giờ nghe được. Ngoại lệ DongLao tương tự:
///    SeaG2P không đọc chữ số và coi gạch nối là dấu câu, nên cách đọc được chuẩn hoá số, gạch nối âm tiết thành
///    khoảng trắng, gấp macron āīūēō (`dongLaoReading`).
/// 3. Mỗi mẩu chữ còn lại: NFC → móc riêng trước khi đọc số (NghiTTS: kana → romaji; vtts: phiên âm tiếng Nhật) → mọi
///    `VietnameseReadingRule` trừ `runtimeReads` (song ngữ: chỉ trong câu tiếng Việt — `VietnameseSentenceGate`).
/// 4. **Bước mã hoá riêng của engine — luôn cuối** (`OfflineTTSTextProfile.Encoding`).
/// 5. Ghép các mẩu, chặn chữ rỗng lần cuối.
///
/// Gọi ở **tầng service** của từng engine (giọng dự phòng nhận chữ gốc và áp cài đặt của chính nó). Khoá tổng hợp / khoá
/// đệm tiếng tính trên chữ **trước** pipeline ⇒ đổi đầu ra ở đây không làm cũ đệm.
enum OfflineTTSTextPipeline {
    /// Chữ đã sẵn sàng cho engine. **Chỉ pipeline tạo được** (`init` là `fileprivate`), và engine / runtime offline chỉ
    /// nhận kiểu này (`ONNXPiperEngine`, `VieNeuTTSEngine`, bộ phiên âm Turbo, `VttsRuntime`) ⇒ trình đọc mới mà quên đi
    /// qua pipeline là **lỗi biên dịch**, không phải lỗi tiếng phát hiện muộn như vtts từng bỏ sót số thứ tự.
    struct Prepared: Sendable {
        let text: String
        /// Số từ khớp từ điển phiên âm ở bước 2; `nil` khi công tắc từ điển của trình đọc tắt.
        let dictionaryHits: Int?
        /// Công tắc "Phiên âm tiếng Nhật" của trình đọc lúc chạy.
        let japaneseEnabled: Bool
        /// Cặp "từ→cách đọc" của móc tiếng Nhật trước khi đọc số (vtts, cho log).
        let japaneseChanges: [String]
        /// Cách đọc lấy từ từ điển phiên âm (bước 2), đúng như đã chèn vào `text`.
        let dictionaryReadings: [String]
        /// Cách đọc của móc tiếng Nhật (vế phải của `japaneseChanges`, vd "U du ma ki").
        let japaneseReadings: [String]

        fileprivate init(
            text: String,
            dictionaryHits: Int?,
            japaneseEnabled: Bool,
            japaneseChanges: [String],
            dictionaryReadings: [String] = [],
            japaneseReadings: [String] = []
        ) {
            self.text = text
            self.dictionaryHits = dictionaryHits
            self.japaneseEnabled = japaneseEnabled
            self.japaneseChanges = japaneseChanges
            self.dictionaryReadings = dictionaryReadings
            self.japaneseReadings = japaneseReadings
        }
    }

    /// Cài đặt ảnh hưởng tới chữ — đọc **một lần** mỗi lượt gọi.
    struct Settings {
        let numericNormalization: Bool
        let dictionaryEnabled: Bool
        let japaneseEnabled: Bool
        /// Cấu hình của bước mã hoá NghiTTS; `nil` với engine khác.
        let piper: PreprocessorRuntimeConfig?

        static func load(for profile: OfflineTTSTextProfile) -> Settings {
            let defaults = UserDefaults.standard
            let numericKey = PreprocessorSettingKey.numericNormalizationEnabled
            return Settings(
                numericNormalization: defaults.object(forKey: numericKey) == nil ? true : defaults.bool(forKey: numericKey),
                dictionaryEnabled: profile.dictionary.kind.isEnabled,
                japaneseEnabled: TTSJapaneseTransliterationSettings.isEnabled(forTool: profile.tool, defaults: defaults),
                piper: profile.encoding == .piperPhonemes ? PreprocessorRuntimeConfig.load() : nil
            )
        }
    }

    // MARK: - Lối vào

    static func prepare(_ text: String, profile: OfflineTTSTextProfile) async -> Prepared {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return Prepared(text: "", dictionaryHits: nil, japaneseEnabled: false, japaneseChanges: [])
        }
        let settings = Settings.load(for: profile)
        // Từ điển chụp một lần mỗi lượt gọi (`OfflineTTSPhoneticLexicon.snapshot`), bước 2 và bước mã hoá dùng chung.
        var lexicon: (any OfflineTTSPhoneticLexicon)?
        if settings.dictionaryEnabled {
            lexicon = await profile.dictionary.kind.snapshot()
        }
        let table = lexicon?.entries ?? [:]
        // Từ điển phiên âm chung (1.3.1213) — sau từ điển riêng, xem `dictionaryPieces`.
        let common = TTSToolPhoneticDictionary.shared.commonEntriesIfEnabled()
        let split = dictionaryPieces(of: text, profile: profile, lexicon: lexicon, common: common)

        var outputs: [String] = []
        outputs.reserveCapacity(split.pieces.count)
        var japaneseChanges: [String] = []
        for piece in split.pieces {
            if let reading = piece.reading {
                outputs.append(profile.encoding == .viPocketText
                    ? viPocketReading(reading, profile: profile, settings: settings)
                    : profile.dictionary.kind == .dongLao
                        ? dongLaoReading(reading, profile: profile, settings: settings)
                        : reading)
                continue
            }
            let normalized = normalizeStage(piece.raw, profile: profile, settings: settings)
            japaneseChanges += normalized.japaneseChanges
            outputs.append(await encode(normalized.text, profile: profile, settings: settings, table: table))
        }

        let assembled = assemble(split, outputs: outputs, scope: profile.dictionary.scope)
        if split.hits > 0, profile.dictionary.scope == .joinedWords {
            AppLogger.shared.log("🚀 [TextPipeline] \(profile.tool): \(split.hits) từ nối có trong từ điển phiên âm, tra trên chữ gốc.")
        }
        return Prepared(
            text: assembled.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "" : assembled,
            dictionaryHits: lexicon == nil && common.isEmpty ? nil : split.hits,
            japaneseEnabled: settings.japaneseEnabled,
            japaneseChanges: japaneseChanges,
            dictionaryReadings: split.pieces.compactMap(\.reading),
            // Cặp do `TTSJapaneseTextTransliterator` sinh có dạng "từ→cách đọc"; từ gốc không chứa "→".
            japaneseReadings: japaneseChanges.compactMap { change in
                change.range(of: "→").map { String(change[$0.upperBound...]) }
            }
        )
    }

    /// Chỉ bước 3 (NFC → móc → luật đọc), không từ điển, không mã hoá — đồng bộ, cho chỗ cần đoán chữ engine sẽ thấy mà
    /// không đổi được nó (bộ chọn model đọc lai VieNeu: đầu vào đổi là model đổi ⇒ tiếng đổi).
    static func normalize(_ text: String, profile: OfflineTTSTextProfile) -> String {
        normalizeStage(text, profile: profile, settings: Settings.load(for: profile)).text
    }

    // MARK: - Các bước

    private static func normalizeStage(
        _ text: String,
        profile: OfflineTTSTextProfile,
        settings: Settings
    ) -> (text: String, japaneseChanges: [String]) {
        var e = text.precomposedStringWithCanonicalMapping
        var changes: [String] = []
        switch profile.japanese {
        case .nghi:
            // Tra bảng kana theo `String` (so khớp chính tắc) ⇒ kết quả như khi chạy trước NFC.
            if settings.japaneseEnabled { e = JapaneseTransliterator.convertToRomaji(e) }
        case .spelling:
            if settings.japaneseEnabled {
                let result = TTSJapaneseTextTransliterator.applyReportingChanges(e, tool: profile.tool)
                e = result.text
                changes = result.changes
            }
        case .vieNeuNames:
            break  // ở bước mã hoá
        }

        let numeric = settings.numericNormalization
        let skipped = profile.runtimeReads
        switch profile.language {
        case .vietnameseOnly:
            e = VietnameseTextNormalizer.normalize(e, numericNormalization: numeric, skipping: skipped)
        case .bilingual:
            e = VietnameseSentenceGate.transformVietnameseSentences(in: e) {
                VietnameseTextNormalizer.normalize($0, numericNormalization: numeric, skipping: skipped)
            }
        }
        return (e, changes)
    }

    /// Cách đọc từ điển cho ViPocket: mã hoá engine trước (`50k` ⇒ "50 nghìn", `C++`, gỡ gạch nối
    /// âm tiết Việt), chữ số còn lại chuẩn hoá số như chữ thường (tokenizer bỏ chữ số), rồi mã hoá
    /// lần nữa để gỡ gạch nối luật đơn vị vừa sinh ("ki-lô-mét"). Không chữ số ⇒ chỉ mã hoá một lượt.
    private static func viPocketReading(
        _ reading: String,
        profile: OfflineTTSTextProfile,
        settings: Settings
    ) -> String {
        let encoded = ViPocketTextEncoding.encode(reading)
        guard encoded.rangeOfCharacter(from: .decimalDigits) != nil else { return encoded }
        let normalized = VietnameseTextNormalizer.normalize(
            encoded,
            numericNormalization: settings.numericNormalization,
            skipping: profile.runtimeReads
        )
        return ViPocketTextEncoding.encode(normalized)
    }

    /// Cách đọc từ điển cho DongLao: SeaG2P phonemize chữ thường nhưng **không** đọc chữ số
    /// (token số rơi vào nhánh OOV) và gạch nối âm tiết ("ki-lô-mét", "u-chi-ha") thành dấu câu
    /// bị `dtts_ids_from_phonemes` bỏ ⇒ chữ số chuẩn hoá số như chữ thường (tôn trọng công tắc
    /// "Chuẩn hóa cách đọc số"), gạch nối giữa hai chữ thành khoảng trắng, gấp macron
    /// āīūēō về aeiou (SeaG2P không tra được). Áp cả cách đọc từ điển chung khi đọc DongLao.
    private static func dongLaoReading(
        _ reading: String,
        profile: OfflineTTSTextProfile,
        settings: Settings
    ) -> String {
        var text = reading
        for (macron, plain) in [("ā", "a"), ("ī", "i"), ("ū", "u"), ("ē", "e"), ("ō", "o"),
                                ("Ā", "A"), ("Ī", "I"), ("Ū", "U"), ("Ē", "E"), ("Ō", "O")] {
            text = text.replacingOccurrences(of: macron, with: plain)
        }
        if text.rangeOfCharacter(from: .decimalDigits) != nil {
            text = VietnameseTextNormalizer.normalize(
                text,
                numericNormalization: settings.numericNormalization,
                skipping: profile.runtimeReads
            )
        }
        // Gạch nối kẹp giữa hai chữ là ranh giới âm tiết trong cách đọc, không phải dấu câu.
        let characters = Array(text)
        var result = ""
        for (index, character) in characters.enumerated() {
            if character == "-", index > 0, index + 1 < characters.count,
               characters[index - 1].isLetter, characters[index + 1].isLetter {
                result.append(" ")
            } else {
                result.append(character)
            }
        }
        return result
    }

    private static func encode(
        _ text: String,
        profile: OfflineTTSTextProfile,
        settings: Settings,
        table: [String: String]
    ) async -> String {
        switch profile.encoding {
        case .piperPhonemes:
            return await TextPreprocessor.shared.encodeForPiper(text, config: settings.piper ?? PreprocessorRuntimeConfig.load())
        case .vieNeuRawPhonemes:
            return VieNeuJapanesePreprocessor.encode(text, table: table, nameSyllablesEnabled: settings.japaneseEnabled)
        case .plainText:
            return text
        case .viPocketText:
            return ViPocketTextEncoding.encode(text)
        }
    }
}

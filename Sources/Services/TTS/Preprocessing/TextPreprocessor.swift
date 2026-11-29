import Foundation

enum PreprocessorSettingKey {
    static let numericNormalizationEnabled = "preprocessorNumericNormalizationEnabled"
    static let dictionaryReplacementEnabled = "preprocessorDictionaryReplacementEnabled"
    static let transliterationEnabled = "preprocessorTransliterationEnabled"
}


private enum PreprocessorConfig {
    static let transliterationCacheLimit = 4096
    static let transliterationCacheEvictionBatch = 512
}


struct PreprocessorRuntimeConfig {
    let numericNormalizationEnabled: Bool
    let dictionaryReplacementEnabled: Bool
    /// Từ 1.3.973 chỉ còn là "Phiên âm tiếng Anh"; tiếng Nhật theo `japaneseTransliterationEnabled`.
    let transliterationEnabled: Bool
    /// "Phiên âm tiếng Nhật" của NghiTTS (`TTSJapaneseTransliterationSettings`, lưu riêng từng trình đọc).
    let japaneseTransliterationEnabled: Bool
    /// Có ít nhất một bộ phiên âm (Anh / Nhật) đang bật ⇒ phải duyệt từng token.
    var transliteratesTokens: Bool { transliterationEnabled || japaneseTransliterationEnabled }

    static func load() -> PreprocessorRuntimeConfig {
        let defaults = UserDefaults.standard

        func boolValue(for key: String, fallback defaultValue: Bool) -> Bool {
            guard defaults.object(forKey: key) != nil else { return defaultValue }
            return defaults.bool(forKey: key)
        }

        return PreprocessorRuntimeConfig(
            numericNormalizationEnabled: boolValue(for: PreprocessorSettingKey.numericNormalizationEnabled, fallback: true),
            dictionaryReplacementEnabled: boolValue(for: PreprocessorSettingKey.dictionaryReplacementEnabled, fallback: true),
            transliterationEnabled: boolValue(for: PreprocessorSettingKey.transliterationEnabled, fallback: true),
            japaneseTransliterationEnabled: TTSJapaneseTransliterationSettings.isEnabled(
                forTool: TTSJapaneseTransliterationSettings.nghiTool, defaults: defaults
            )
        )
    }
}


enum PreprocessorRegex {
    static let emoji = try! NSRegularExpression(
        pattern: "[\u{1F600}-\u{1F64F}]|[\u{1F300}-\u{1F5FF}]|[\u{1F680}-\u{1F6FF}]|[\u{1F1E0}-\u{1F1FF}]|[\u{2600}-\u{26FF}]|[\u{2700}-\u{27BF}]|[\u{1F900}-\u{1F9FF}]|[\u{1F018}-\u{1F270}]|[\u{238C}-\u{2454}]|[\u{20D0}-\u{20FF}]|\u{FE0F}|\u{200D}",
        options: []
    )
    static let bracketQuotes = try! NSRegularExpression(pattern: #"[']"#, options: [])
    static let whitespaceBeforePeriod = try! NSRegularExpression(pattern: #"\s—"#, options: [])
    static let underscoreWord = try! NSRegularExpression(pattern: #"\b_\b"#, options: [])
    static let nonDigitDash = try! NSRegularExpression(pattern: #"(?<!\d)-(?!\d)"#, options: [])
    static let allowedChars = try! NSRegularExpression(pattern: #"[^\u0000-\u024F\u1E00-\u1EFF\u3000-\u303F\u3040-\u30FF\uFF00-\uFFEF]"#, options: [])
    static let whitespaceCollapse = try! NSRegularExpression(pattern: #"\s+"#, options: [])

    static let wordTokens = try! NSRegularExpression(pattern: #"[a-zA-Z0-9_\u00C0-\u1EFF]+"#, options: [])
    static let token = try! NSRegularExpression(pattern: #"[a-zA-Z0-9_\u00C0-\u1EFF]+(?:[-.][a-zA-Z0-9_\u00C0-\u1EFF]+)*"#, options: [])

    static let romajiVowels = "aeiouyăâêôơưáàảãạắằẳẵặấầẩẫậéèẻẽẹếềểễệíìỉĩịóòỏõọốồổỗộớờởỡợúùủũụứừửữựýỳỷỹỵ"
    static let romajiSplit = try! NSRegularExpression(
        pattern: "([^" + romajiVowels + "]*[" + romajiVowels + "]+[^" + romajiVowels + "]*(?![" + romajiVowels + "]))",
        options: []
    )

    static let romajiDoubledConsonant = try! NSRegularExpression(pattern: #"([bcdfghjklmnpqrstvwxz])y"#, options: .caseInsensitive)
    static let romajiFinalY = try! NSRegularExpression(pattern: #"y$"#, options: .caseInsensitive)
}


final actor TextPreprocessor {
    static let shared = TextPreprocessor()

    var wordMap: [String: String] = [:]  // internal: TextPreprocessor+Bulk ở file khác
    private var acronymMap: [String: String] = [:]
    var transliterationCache: [String: String] = [:]
    var transliterationCacheOrder: [String] = []

    func lookupWord(_ key: String) -> String? {
        return wordMap[key]
    }

    func getWordMap() -> [String: String] {
        return wordMap
    }

    func warmUp() {}

    static func getWordsURL() -> URL? {
        let fileManager = FileManager.default
        guard let appSupport = try? fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) else {
            return nil
        }
        let rootURL = appSupport.appendingPathComponent("FreeBook/TTS", isDirectory: true)
        try? fileManager.createDirectory(at: rootURL, withIntermediateDirectories: true)
        return rootURL.appendingPathComponent("non-vietnamese-words.plist")
    }

    func updateWord(key: String, value: String) async throws {
        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let trimmedVal = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else { return }

        wordMap[trimmedKey] = trimmedVal
        try saveWordMapToDisk()

        // Invalidate transliteration cache
        transliterationCache.removeAll()
        transliterationCacheOrder.removeAll()
    }

    func deleteWord(key: String) async throws {
        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        wordMap.removeValue(forKey: trimmedKey)
        try saveWordMapToDisk()

        // Invalidate transliteration cache
        transliterationCache.removeAll()
        transliterationCacheOrder.removeAll()
    }

    func saveWordMapToDisk() throws {
        guard let url = Self.getWordsURL() else {
            throw NSError(domain: "TextPreprocessor", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not locate non-vietnamese-words.plist URL"])
        }

        let plistData = try PropertyListSerialization.data(fromPropertyList: wordMap, format: .xml, options: 0)
        try plistData.write(to: url, options: .atomic)

        Self.preprocessLog("Saved \(wordMap.count) words to \(url.path)")
    }

    private init() {
        let loaded = Self.loadResourcesFromDisk()
        self.wordMap = loaded.wordMap
        self.acronymMap = loaded.acronymMap
    }

    private static func preprocessLog(_ message: @autoclosure () -> String) {
        AppLogger.shared.log(message())
    }

    private func storeTransliteration(_ value: String, for key: String) {
        if transliterationCache[key] == nil {
            if transliterationCache.count >= PreprocessorConfig.transliterationCacheLimit {
                let evictCount = min(PreprocessorConfig.transliterationCacheEvictionBatch, transliterationCacheOrder.count)
                if evictCount > 0 {
                    for staleKey in transliterationCacheOrder.prefix(evictCount) {
                        transliterationCache.removeValue(forKey: String(staleKey))
                    }
                    transliterationCacheOrder.removeFirst(evictCount)
                } else {
                    transliterationCache.removeAll(keepingCapacity: true)
                    transliterationCacheOrder.removeAll(keepingCapacity: true)
                }
            }
            transliterationCacheOrder.append(key)
        }
        transliterationCache[key] = value
    }

    func loadResources() {
        let loaded = Self.loadResourcesFromDisk()
        self.wordMap = loaded.wordMap
        self.acronymMap = loaded.acronymMap
    }

    private static func loadResourcesFromDisk() -> (wordMap: [String: String], acronymMap: [String: String]) {
        let fileManager = FileManager.default
        var wordMap: [String: String] = [:]
        var acronymMap: [String: String] = [:]
        
        // Try loading from Application Support directory
        if let appSupport = try? fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) {
            let rootURL = appSupport.appendingPathComponent("FreeBook/TTS", isDirectory: true)
            try? fileManager.createDirectory(at: rootURL, withIntermediateDirectories: true)
            let wordsURL = rootURL.appendingPathComponent("non-vietnamese-words.plist")
            let acronymsURL = rootURL.appendingPathComponent("acronyms.plist")

            if fileManager.fileExists(atPath: wordsURL.path) {
                wordMap = Self.loadPlist(from: wordsURL)
            }
            if fileManager.fileExists(atPath: acronymsURL.path) {
                acronymMap = Self.loadPlist(from: acronymsURL)
            }
        }

        Self.preprocessLog("Loaded \(wordMap.count) non-Vietnamese words and \(acronymMap.count) acronyms.")
        return (wordMap, acronymMap)
    }

    // MARK: - Plist Loading Helper
    private static func loadPlist(from url: URL) -> [String: String] {
        guard let data = try? Data(contentsOf: url),
              let dict = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: String] else {
            AppLogger.shared.log("Warning: Could not read Plist file at \(url.path)")
            return [:]
        }
        return dict
    }

    // MARK: - Cleaners & Formatters
    private static func cleanEmojisAndSymbols(_ text: String) -> String {
        var e = text
        e = PreprocessorRegex.emoji.stringByReplacingMatches(in: e, options: [], range: NSRange(location: 0, length: e.utf16.count), withTemplate: " ")
        e = PreprocessorRegex.bracketQuotes.stringByReplacingMatches(in: e, options: [], range: NSRange(location: 0, length: e.utf16.count), withTemplate: " ")
        e = PreprocessorRegex.whitespaceBeforePeriod.stringByReplacingMatches(in: e, options: [], range: NSRange(location: 0, length: e.utf16.count), withTemplate: ".")
        e = PreprocessorRegex.underscoreWord.stringByReplacingMatches(in: e, options: [], range: NSRange(location: 0, length: e.utf16.count), withTemplate: " ")
        e = PreprocessorRegex.nonDigitDash.stringByReplacingMatches(in: e, options: [], range: NSRange(location: 0, length: e.utf16.count), withTemplate: " ")
        e = PreprocessorRegex.allowedChars.stringByReplacingMatches(in: e, options: [], range: NSRange(location: 0, length: e.utf16.count), withTemplate: " ")
        e = PreprocessorRegex.whitespaceCollapse.stringByReplacingMatches(in: e, options: [], range: NSRange(location: 0, length: e.utf16.count), withTemplate: " ")
        return e.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Dời sang `VietnameseTextNormalizer` (luật có tên ở `VietnameseReadingRule`); giữ lối vào cũ cho nơi gọi hiện có.
    static func processVietnameseText(_ text: String, config: PreprocessorRuntimeConfig) -> String {
        VietnameseTextNormalizer.normalize(text, numericNormalization: config.numericNormalizationEnabled)
    }

    enum DictionaryType {
        case acronym
        case word
    }

    // Regex `\s+` → " " chỉ đổi chuỗi khi có khoảng trắng liên tiếp hoặc khoảng trắng không phải dấu
    // cách thường; `trimmingCharacters` chỉ có tác dụng khi chuỗi mở/kết bằng khoảng trắng. Vị từ này
    // bao trùm cả hai (thuộc tính White_Space là tập cha của `\s` trong ICU) nên không bỏ sót ca nào.
    private static func needsWhitespaceNormalization(_ text: String) -> Bool {
        var previousWasWhitespace = true  // coi như đứng sau khoảng trắng để bắt luôn ca đầu chuỗi
        for scalar in text.unicodeScalars {
            guard scalar.properties.isWhitespace else {
                previousWasWhitespace = false
                continue
            }
            if previousWasWhitespace || scalar.value != 0x20 { return true }
            previousWasWhitespace = true
        }
        return previousWasWhitespace
    }

    private static func collapseWhitespace(_ text: String) -> String {
        let collapsed = PreprocessorRegex.whitespaceCollapse.stringByReplacingMatches(in: text, options: [], range: NSRange(location: 0, length: text.utf16.count), withTemplate: " ")
        return collapsed.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func replaceDictionaryWords(in text: String, type: DictionaryType, config: PreprocessorRuntimeConfig) -> String {
        guard config.dictionaryReplacementEnabled else {
            return text
        }
        // Tìm toàn bộ các token là từ (word tokens) trong văn bản
        let regex = PreprocessorRegex.wordTokens

        let nsString = text as NSString
        let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsString.length))
        guard !matches.isEmpty else {
            return text
        }

        // Chỉ cần vị trí token: bản cũ còn dựng thêm một chuỗi `.lowercased()` cho **mọi** token mà
        // vòng lặp dưới đây không bao giờ đọc tới.
        let wordRanges = matches.map { $0.range }

        var result = ""
        var lastCopiedIndex = 0
        var i = 0

        while i < wordRanges.count {
            var matchedLength = 0
            var replacement: String? = nil
            var matchStartLoc = 0
            var matchEndLoc = 0

            // Tìm kiếm tham lam (greedy matching): thử khớp cụm từ tối đa 4 từ giảm dần về 1 từ
            for lookAhead in (1...4).reversed() {
                guard i + lookAhead <= wordRanges.count else { continue }

                let startLoc = wordRanges[i].location
                let lastRange = wordRanges[i + lookAhead - 1]
                let endLoc = lastRange.location + lastRange.length

                // Lấy cụm từ gốc từ văn bản ban đầu và chuẩn hóa khoảng trắng để đối chiếu.
                // `cleanEmojisAndSymbols` đã gộp mọi khoảng trắng thành một dấu cách trước đó nên
                // regex ở đây gần như luôn vô ích — chỉ chạy khi cụm từ thật sự cần chuẩn hoá.
                let rawPhrase = nsString.substring(with: NSRange(location: startLoc, length: endLoc - startLoc)).lowercased()
                let phrase = Self.needsWhitespaceNormalization(rawPhrase) ? Self.collapseWhitespace(rawPhrase) : rawPhrase

                // Tra cứu trực tiếp từ bộ nhớ của actor
                let matchedValue = (type == .acronym) ? acronymMap[phrase] : wordMap[phrase]

                if let match = matchedValue {
                    matchedLength = lookAhead
                    replacement = match
                    matchStartLoc = startLoc
                    matchEndLoc = endLoc
                    break
                }
            }

            if let match = replacement, matchedLength > 0 {
                // Sao chép đoạn văn bản không thay đổi từ lastCopiedIndex đến matchStartLoc
                if matchStartLoc > lastCopiedIndex {
                    result += nsString.substring(with: NSRange(location: lastCopiedIndex, length: matchStartLoc - lastCopiedIndex))
                }

                let replacementText = (type == .word) ? "\u{FEFF}\(match)\u{FEFF}" : match
                result += replacementText

                lastCopiedIndex = matchEndLoc
                i += matchedLength
            } else {
                i += 1
            }
        }

        // Sao chép đoạn văn bản còn lại từ lastCopiedIndex đến cuối
        if lastCopiedIndex < nsString.length {
            result += nsString.substring(with: NSRange(location: lastCopiedIndex, length: nsString.length - lastCopiedIndex))
        }

        return result
    }

    private func transliterateToken(_ token: String, config: PreprocessorRuntimeConfig) -> String {
        guard config.transliteratesTokens else { return token }
        let english = config.transliterationEnabled, japanese = config.japaneseTransliterationEnabled

        let folded = token.folding(options: .diacriticInsensitive, locale: nil)
        let cacheKey = folded.lowercased(), longVowel = ForeignScriptClassifier.hasHepburnLongVowel(token)  // ō bị gấp ở trên
        // Kết quả phụ thuộc hai công tắc Anh / Nhật (1.3.973) và nguyên âm dài của token gốc (1.3.1136) ⇒ khoá đệm mang cả ba.
        let storeKey = (longVowel ? "ō|" : "") + (english && japanese ? cacheKey : (english ? "e|" : "j|") + cacheKey)

        if let cached = transliterationCache[storeKey] {
            return cached
        }

        // Tiếng Nhật trước (khi bật), còn lại theo luật tiếng Anh (khi bật); tắt cả hai nhánh của từ đó ⇒ giữ nguyên.
        func reading(of word: String) -> String {
            if japanese, JapaneseTransliterator.isJapaneseRomaji(word) { return JapaneseTransliterator.transliterateRomaji(word) }
            return english ? EnglishPhonemeTransliterator.transliterate(word) : word
        }

        let transliterated: String
        if config.dictionaryReplacementEnabled, let dictMatch = lookupWord(cacheKey) {
            transliterated = dictMatch
        } else if japanese, JapaneseTransliterator.isJapaneseRomaji(cacheKey, hadLongVowel: longVowel) {
            transliterated = JapaneseTransliterator.transliterateRomaji(cacheKey)
        } else if cacheKey.contains("-") || cacheKey.contains(".") {
            var partsResult = ""
            var currentPart = ""
            func flushPart() {
                guard !currentPart.isEmpty else { return }
                partsResult += VietnameseWordChecker.isVietnameseWord(currentPart) ? currentPart : reading(of: currentPart)
                currentPart = ""
            }
            for char in cacheKey {
                if char == "-" || char == "." {
                    flushPart()
                    partsResult.append(char)
                } else {
                    currentPart.append(char)
                }
            }
            flushPart()
            transliterated = partsResult
        } else if english {
            transliterated = EnglishPhonemeTransliterator.transliterate(cacheKey)
        } else {
            return token
        }

        storeTransliteration(transliterated, for: storeKey)
        return transliterated
    }

    // MARK: - Main Preprocess Pipeline
    func preprocess(_ text: String) -> String {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Self.preprocessLog("🚀 [Preprocess] Text is empty, returning empty string.")
            return ""
        }

        let runtimeConfig = PreprocessorRuntimeConfig.load()
        // Từ nối có trong từ điển (`Kamar-Taj`, `S.H.I.E.L.D`): tra trên chữ gốc, trước khi số La Mã / dọn `-` làm vỡ token.
        if let joined = preprocessAroundJoinedWords(text, config: runtimeConfig) { return joined }

        // 0. Chuyển đổi Hiragana/Katakana tiếng Nhật sang Romaji
        let pipelineInput: String
        if runtimeConfig.japaneseTransliterationEnabled {
            pipelineInput = JapaneseTransliterator.convertToRomaji(text)
        } else {
            pipelineInput = text
        }

        let processedVi = Self.processVietnameseText(pipelineInput, config: runtimeConfig)

        let cleaned = Self.cleanEmojisAndSymbols(processedVi)

        let lowercased = cleaned.lowercased()

        // 1. Thay thế từ viết tắt (Acronyms) khi config bật
        var replacedText = lowercased
        if runtimeConfig.dictionaryReplacementEnabled {
            replacedText = replaceDictionaryWords(in: lowercased, type: .acronym, config: runtimeConfig)

            // 2. Tiến hành khớp từ điển tiếng Anh và chạy bộ quy tắc
            replacedText = replaceDictionaryWords(in: replacedText, type: .word, config: runtimeConfig)
        }

        let shouldProcessTokens = runtimeConfig.dictionaryReplacementEnabled || runtimeConfig.transliteratesTokens

        var result = replacedText
        if shouldProcessTokens {
            let nsString = replacedText as NSString
            let matches = PreprocessorRegex.token.matches(in: replacedText, options: [], range: NSRange(location: 0, length: nsString.length))

            result = ""
            var lastOffset = 0

            for (tokenIndex, match) in matches.enumerated() {
                if match.range.location > lastOffset {
                    let gapRange = NSRange(location: lastOffset, length: match.range.location - lastOffset)
                    result += nsString.substring(with: gapRange)
                }

                let token = nsString.substring(with: match.range)

                // Kiểm tra xem token này có phải đã được xử lý bởi từ điển (Sentinel check) hay không
                var isTranslatedByDict = false
                if match.range.location > 0 {
                    let prevCharRange = NSRange(location: match.range.location - 1, length: 1)
                    if nsString.substring(with: prevCharRange) == "\u{FEFF}" {
                        isTranslatedByDict = true
                    }
                }

                let processedToken: String
                if isTranslatedByDict {
                    processedToken = token
                } else if runtimeConfig.transliteratesTokens && token.count > 1 && token != "mc" && VietnameseTokenGate.shouldTransliterate(token, at: tokenIndex, in: matches, source: nsString) {
                    // Tự động chuẩn hóa dấu phụ (ví dụ: ryū -> ryu, arigatō -> arigato)
                    processedToken = transliterateToken(token, config: runtimeConfig)
                } else {
                    processedToken = token
                }

                result += processedToken
                lastOffset = match.range.location + match.range.length
            }

            if lastOffset < nsString.length {
                let gapRange = NSRange(location: lastOffset, length: nsString.length - lastOffset)
                result += nsString.substring(with: gapRange)
            }
        }

        // Loại bỏ sentinel trước khi trả về kết quả
        let cleanedResult = result.replacingOccurrences(of: "\u{FEFF}", with: "")
        Self.preprocessLog("🚀 [Preprocess] Finish preprocessing. Output: '\(cleanedResult)'")
        return cleanedResult
    }
}

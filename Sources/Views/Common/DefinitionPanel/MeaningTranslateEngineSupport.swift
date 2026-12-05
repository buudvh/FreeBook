import Foundation

/// Mã ngôn ngữ mà cặp nút **EN · VI** của một tiện ích dịch gửi cho `translate.js` (cụm nút dịch ở hàng aa…AA —
/// `MeaningTranslateButtonRow`, 2026-12-05). Lấy đúng mã tiện ích khai ở `language.js` (có thể là `zh-CN`, `en-US`…),
/// khớp tiền tố như `TranslationExtensionCatalog.Options.defaultLanguages`.
///
/// - Nguồn: ngôn ngữ Trung tiện ích khai; không có thì "Tự nhận" (`""`) nếu tiện ích hỗ trợ; không có cả hai ⇒ `nil`, hai
///   nút của tiện ích mờ.
/// - Đích: mã tiếng Anh / tiếng Việt trong danh sách đích; tiện ích có danh sách đích mà thiếu ngôn ngữ đó ⇒ `nil`, nút đó mờ.
/// - Tiện ích không khai ngôn ngữ nào, hoặc đọc danh sách lỗi ⇒ đoán `zh` → `en` / `vi` (mặc định của tiện ích dịch).
struct MeaningTranslateEngineSupport: Equatable, Sendable {
    enum Target: Hashable, Sendable {
        case english, vietnamese

        var code: String { self == .english ? "en" : "vi" }
        var badgeText: String { self == .english ? "EN" : "VI" }
        var languageName: String { self == .english ? "tiếng Anh" : "tiếng Việt" }
    }

    let from: String?
    let english: String?
    let vietnamese: String?

    func languageId(for target: Target) -> String? {
        target == .english ? english : vietnamese
    }

    /// Dịch được sang `target` (có mã nguồn và mã đích).
    func supports(_ target: Target) -> Bool {
        from != nil && languageId(for: target) != nil
    }

    static let fallback = MeaningTranslateEngineSupport(from: "zh", english: "en", vietnamese: "vi")

    static func load(packageId: String) async -> MeaningTranslateEngineSupport {
        do {
            let options = try await TranslationExtensionCatalog.shared.options(packageId: packageId)
            return resolve(sources: options.sourceLanguages, targets: options.targetLanguages)
        } catch {
            let message = TranslationExtensionResultParser.shortMessage(for: error)
            AppLogger.shared.log("❌ [MeaningTranslate] Không đọc được ngôn ngữ của tiện ích \(packageId): \(message) — đoán zh → en / vi")
            return fallback
        }
    }

    static func resolve(
        sources: [TranslationLanguageOption],
        targets: [TranslationLanguageOption]
    ) -> MeaningTranslateEngineSupport {
        let concreteSources = sources.filter { !$0.id.isEmpty }
        guard !concreteSources.isEmpty || !targets.isEmpty else { return fallback }
        let from = concreteSources.first(where: { matches($0.id, "zh") })?.id
            ?? (sources.contains(where: { $0.id.isEmpty }) ? "" : nil)
        func target(_ code: String) -> String? {
            targets.isEmpty ? code : targets.first(where: { matches($0.id, code) })?.id
        }
        return MeaningTranslateEngineSupport(from: from, english: target("en"), vietnamese: target("vi"))
    }

    /// Chép luật của `TranslationExtensionCatalog.Options.matches` (hàm đó `private`).
    private static func matches(_ id: String, _ code: String) -> Bool {
        let lowered = id.lowercased()
        return lowered == code || lowered.hasPrefix(code + "-") || lowered.hasPrefix(code + "_")
    }
}

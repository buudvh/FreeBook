import Foundation

/// Lấy danh sách model của một provider theo đúng định dạng API của nó.
enum AIModelCatalogLoader {
    static func fetch(for profile: AIProviderProfile) async throws -> [String] {
        // Chế độ AI của Google / ChatGPT Web không có danh sách model — không rơi sang nhánh OpenAI.
        guard !profile.hasFixedWebModel else { return profile.availableModels }
        let models: [String]
        if profile.isGeminiWeb {
            models = try await GeminiWebClient.shared.fetchAvailableModels()
        } else if profile.apiFormat == "anthropic" {
            models = try await AnthropicClient.shared.fetchAvailableModels(
                baseURL: profile.baseURL,
                apiKey: profile.apiKey,
                apiKeys: profile.allEffectiveApiKeys(),
                authHeader: profile.anthropicAuthHeader
            )
        } else {
            models = try await OpenAIClient.shared.fetchAvailableModels(
                baseURL: profile.baseURL,
                apiKey: profile.apiKey,
                apiKeys: profile.allEffectiveApiKeys()
            )
        }
        var seen = Set<String>()
        // API Gemini kiểu OpenAI trả `models/gemini-…`; gọi chat bằng tên trần vẫn đúng và gọn hơn.
        return models
            .map { $0.hasPrefix("models/") ? String($0.dropFirst("models/".count)) : $0 }
            .filter { seen.insert($0).inserted }
    }
}

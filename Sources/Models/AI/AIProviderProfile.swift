import Foundation

/// Đại diện cho cấu hình độc lập của một Provider AI.
public struct AIProviderProfile: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var baseURL: String
    public var apiKey: String
    public var selectedModel: String
    public var availableModels: [String]
    public var temperature: Double
    public var isCustom: Bool
    public var authType: String
    public var apiFormat: String
    public var anthropicAuthHeader: String
    public var apiKeys: [String]
    public var refreshToken: String?
    public var tokenExpiresAt: Date?
    public var accountEmail: String?
    /// Kết quả "Load từ API" gần nhất (`AIModelList.lastLoaded`).
    public var lastLoadedModels: [String] = []

    /// Danh sách model + model đang chọn, đọc ghi qua một chỗ (`AIModelList`).
    public var modelList: AIModelList {
        get { AIModelList(models: availableModels, selected: selectedModel, lastLoaded: lastLoadedModels) }
        set {
            availableModels = newValue.models
            selectedModel = newValue.selected
            lastLoadedModels = newValue.lastLoaded
        }
    }

    public init(
        id: String,
        name: String,
        baseURL: String,
        apiKey: String = "",
        apiKeys: [String] = [],
        selectedModel: String = "",
        availableModels: [String] = [],
        temperature: Double = 0.3,
        isCustom: Bool = false,
        authType: String = "apiKey",
        apiFormat: String = "openai",
        anthropicAuthHeader: String = "bearer",
        refreshToken: String? = nil,
        tokenExpiresAt: Date? = nil,
        accountEmail: String? = nil
    ) {
        self.id = id
        self.name = name
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.apiKeys = apiKeys
        self.selectedModel = selectedModel.isEmpty ? (availableModels.first ?? "") : selectedModel
        self.availableModels = availableModels
        self.temperature = temperature
        self.isCustom = isCustom
        self.authType = authType
        self.apiFormat = apiFormat
        self.anthropicAuthHeader = anthropicAuthHeader
        self.refreshToken = refreshToken
        self.tokenExpiresAt = tokenExpiresAt
        self.accountEmail = accountEmail
    }

    enum CodingKeys: String, CodingKey {
        case id, name, baseURL, apiKey, apiKeys, selectedModel, availableModels, temperature, isCustom, authType, apiFormat, anthropicAuthHeader, refreshToken, tokenExpiresAt, accountEmail, lastLoadedModels
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        baseURL = try container.decode(String.self, forKey: .baseURL)
        apiKey = try container.decode(String.self, forKey: .apiKey)
        apiKeys = try container.decodeIfPresent([String].self, forKey: .apiKeys) ?? []
        selectedModel = try container.decode(String.self, forKey: .selectedModel)
        availableModels = try container.decode([String].self, forKey: .availableModels)
        temperature = try container.decode(Double.self, forKey: .temperature)
        isCustom = try container.decode(Bool.self, forKey: .isCustom)
        authType = try container.decodeIfPresent(String.self, forKey: .authType) ?? "apiKey"
        apiFormat = try container.decodeIfPresent(String.self, forKey: .apiFormat) ?? "openai"
        anthropicAuthHeader = try container.decodeIfPresent(String.self, forKey: .anthropicAuthHeader) ?? "bearer"
        refreshToken = try container.decodeIfPresent(String.self, forKey: .refreshToken)
        tokenExpiresAt = try container.decodeIfPresent(Date.self, forKey: .tokenExpiresAt)
        accountEmail = try container.decodeIfPresent(String.self, forKey: .accountEmail)
        lastLoadedModels = try container.decodeIfPresent([String].self, forKey: .lastLoadedModels) ?? []
    }

    /// Trả về tất cả các API key hợp lệ (loại bỏ dòng trống). Nếu `apiKeys` rỗng, fallback về `[apiKey]`.
    public func allEffectiveApiKeys() -> [String] {
        let filtered = apiKeys
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !filtered.isEmpty {
            return filtered
        }
        let single = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        return single.isEmpty ? [] : [single]
    }


    /// Dùng khi chưa có provider nào. Không ghi sẵn tên model: tên cũ dần, danh sách thật lấy từ "Load từ API".
    public static let defaultGemini = AIProviderProfile(
        id: "gemini",
        name: "Google Gemini",
        baseURL: "https://generativelanguage.googleapis.com/v1beta/openai/",
        temperature: 0.3,
        isCustom: false
    )

    /// Chế độ AI của Google Search (`google.com/search?udm=50`) qua trang web trong WKWebView ẩn (1.3.609): không key,
    /// không chọn model, không temperature — chỉ chat và quét tên riêng (xem `GoogleAIModeClient`).
    public static let defaultGoogleAIMode = AIProviderProfile(
        id: "googleAIMode",
        name: "Google Chế độ AI",
        baseURL: "https://www.google.com",
        selectedModel: "ai-mode",
        availableModels: ["ai-mode"],
        temperature: 0.3,
        isCustom: false,
        authType: "googleWebSession",
        apiFormat: "googleAIMode"
    )

    /// ChatGPT qua trang web `chatgpt.com` trong WKWebView ẩn (1.3.971): không key; chưa đăng nhập thì chạy trang ẩn danh,
    /// đã đăng nhập trong trình duyệt của app thì chạy bằng tài khoản đó. Không chọn model, không temperature — chat và
    /// quét tên riêng (xem `ChatGPTWebClient`).
    public static let defaultChatGPTWeb = AIProviderProfile(
        id: "chatgptWeb",
        name: "ChatGPT Web",
        baseURL: "https://chatgpt.com",
        selectedModel: "chatgpt",
        availableModels: ["chatgpt"],
        temperature: 0.3,
        isCustom: false,
        authType: "chatgptWebSession",
        apiFormat: "chatgptWeb"
    )

    /// Provider Gemini Web: không key, không temperature, chỉ chat — các chỗ rẽ nhánh client dựa vào cờ này.
    public var isGeminiWeb: Bool {
        apiFormat == "geminiWeb"
    }

    /// Provider Chế độ AI của Google (1.3.609): mọi chỗ rẽ nhánh theo provider phải xét cờ này **trước** nhánh `else`
    /// rơi về `OpenAIClient`.
    public var isGoogleAIMode: Bool {
        apiFormat == "googleAIMode"
    }

    /// Provider ChatGPT Web (1.3.971): mọi chỗ rẽ nhánh theo provider phải xét cờ này **trước** nhánh `else` rơi
    /// về `OpenAIClient`.
    public var isChatGPTWeb: Bool {
        apiFormat == "chatgptWeb"
    }

    /// Provider chạy bằng **trang web** không có model để chọn và không nhận temperature (Chế độ AI của Google, ChatGPT
    /// Web) — màn Cấu hình AI ẩn khối model / temperature, "Load từ API" không chạy.
    public var hasFixedWebModel: Bool {
        isGoogleAIMode || isChatGPTWeb
    }

    /// Mặc định không lưu sẵn profile rỗng nào, chỉ lưu khi người dùng chủ động thêm.
    public static var defaultProfiles: [AIProviderProfile] {
        []
    }
}

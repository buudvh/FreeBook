import Foundation

/// Từ điển phiên âm của DongLao cho `OfflineTTSTextPipeline` — **chưa có kho riêng** (chủ đích bỏ qua
/// khi nối engine, tránh phình phạm vi như `ViPocketPhoneticDictionary`): bản này luôn tắt / rỗng để
/// profile `.dongLao` khai đủ trường bắt buộc. Từ điển chung "Tất cả trình đọc"
/// (`TTSToolPhoneticDictionary.commonEntriesIfEnabled`) vẫn áp dụng ở bước 2 của pipeline như mọi
/// trình đọc offline. Khi nào làm từ điển riêng thì thay thân bản này bằng kho thật + công tắc
/// `donglaoDictionaryEnabled`, thêm vào `TTSSettingsSnapshot` + fingerprint giọng dự phòng.
struct DongLaoPhoneticLexicon: OfflineTTSPhoneticLexicon {
    static var isEnabled: Bool { false }

    static func snapshot() async -> DongLaoPhoneticLexicon {
        DongLaoPhoneticLexicon()
    }

    var entries: [String: String] { [:] }

    func reading(of word: String) -> String? { nil }
}

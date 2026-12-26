import Foundation

/// Cài đặt thuyết minh phim, chung cho mọi phim (`UserDefaults`, đi theo bản sao lưu).
struct VideoDubbingSettings: Codable, Equatable {
    static let defaultsKey = "videoDubbingSettings"
    /// Câu dài hơn chỗ trống thì đọc nhanh tới mức này (phim đang ở 1×).
    static let maximumSpeed = 1.6
    /// Câu trễ hơn số giây này so với phim thì bỏ.
    static let maximumDelay = 2.0

    var isEnabled = false
    /// `CloneSampleSynthesizer.Option.id`; rỗng = tự chọn (giọng của trình đọc nếu dùng được).
    var voiceOptionId = ""
    var voiceVolume = 1.0
    /// Tiếng phim trong lúc đang đọc một câu.
    var filmVolume = 0.3
    var hidesSubtitles = false

    static func load() -> VideoDubbingSettings {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey) else { return VideoDubbingSettings() }
        return (try? JSONDecoder().decode(VideoDubbingSettings.self, from: data)) ?? VideoDubbingSettings()
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.defaultsKey)
    }
}

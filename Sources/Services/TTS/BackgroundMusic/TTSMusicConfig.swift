import Foundation

/// Cài đặt nhạc nền của TTS (một bản chung, hoặc một bản cho riêng một truyện: `TTSMusicStore`).
struct TTSMusicConfig: Codable, Equatable, Sendable {
    var isEnabled = false
    /// `TTSMusicSound.id`.
    var soundId = TTSMusicSound.builtIn[0].id
    /// 0…1, nhân thẳng vào biên độ.
    var volume = 0.25
    var fadesBeforeSleepTimer = true
    var pausesWithReading = true
}

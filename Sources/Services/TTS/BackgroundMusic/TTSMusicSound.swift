import Foundation

/// Một tiếng nền: bốn tiếng đóng sẵn trong app (tạo bằng `Scripts/generate_background_sounds.py`, lặp không hở) hoặc file
/// người dùng thêm (`TTSMusicLibrary`).
struct TTSMusicSound: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let systemImage: String
    let isCustom: Bool

    static let builtIn: [TTSMusicSound] = [
        TTSMusicSound(id: "rain", title: "Mưa rơi", systemImage: "cloud.rain", isCustom: false),
        TTSMusicSound(id: "waves", title: "Sóng biển", systemImage: "water.waves", isCustom: false),
        TTSMusicSound(id: "fire", title: "Lửa trại", systemImage: "flame", isCustom: false),
        TTSMusicSound(id: "wind", title: "Gió rừng", systemImage: "wind", isCustom: false)
    ]

    private static let customPrefix = "file:"

    static func custom(fileName: String) -> TTSMusicSound {
        TTSMusicSound(
            id: customPrefix + fileName, title: (fileName as NSString).deletingPathExtension,
            systemImage: "music.note", isCustom: true
        )
    }

    /// Tên file trong thư mục nhạc của người dùng; `nil` ⇒ tiếng đóng sẵn.
    static func customFileName(id: String) -> String? {
        id.hasPrefix(customPrefix) ? String(id.dropFirst(customPrefix.count)) : nil
    }
}

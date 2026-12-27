import Foundation

/// Một ô ở màn "Nhạc nền": tiếng tải về (`TTSMusicTrack`) hoặc file người dùng thêm (`TTSMusicLibrary`).
struct TTSMusicSound: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let group: TTSMusicGroup

    var isCustom: Bool { group == .custom }

    static let online: [TTSMusicSound] = TTSMusicTrack.all.map {
        TTSMusicSound(id: $0.id, title: $0.title, group: $0.group)
    }

    private static let customPrefix = "file:"

    static func custom(fileName: String) -> TTSMusicSound {
        TTSMusicSound(
            id: customPrefix + fileName, title: (fileName as NSString).deletingPathExtension, group: .custom
        )
    }

    /// Tên file trong thư mục nhạc của người dùng; `nil` ⇒ tiếng tải về.
    static func customFileName(id: String) -> String? {
        id.hasPrefix(customPrefix) ? String(id.dropFirst(customPrefix.count)) : nil
    }
}

import Foundation

/// Một tiếng nền tải về từ `tts/music/` của kho dữ liệu app. Tên, nhóm, tác giả, giấy phép ở `background-music.json`;
/// link, sha256, dung lượng ở `data-urls.json` (`tts.music`). Hai file nối nhau qua `id` (= tên file `.m4a`).
struct TTSMusicTrack: Decodable, Identifiable, Sendable {
    let id: String
    let group: TTSMusicGroup
    let title: String
    /// Tên bản gốc của tác giả.
    let work: String
    let author: String
    /// Trang gốc; rỗng ⇒ tiếng FreeBook tự tạo.
    let source: String
    let license: String

    static let all: [TTSMusicTrack] = {
        guard let url = Bundle.main.url(forResource: "background-music", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let tracks = try? JSONDecoder().decode([TTSMusicTrack].self, from: data) else {
            AppLogger.shared.log("❌ [TTSMusic] Thiếu hoặc hỏng background-music.json trong app")
            return []
        }
        return tracks
    }()

    static func find(_ id: String) -> TTSMusicTrack? {
        all.first { $0.id == id }
    }

    /// Dung lượng tải theo `id`, đọc manifest một lần.
    static let downloadBytes: [String: Int64] = Dictionary(uniqueKeysWithValues: all.map { track in
        (track.id, AppDataManifest.fileInt64(manifestPath, named: track.fileName, key: "sizeBytes") ?? 0)
    })

    /// Bốn tiếng đóng sẵn trong app của 1.3.1451–1.3.1458 đã thay bằng bản thu thật cùng loại.
    static func currentId(_ soundId: String) -> String {
        switch soundId {
        case "waves": return "ocean"
        case "fire": return "campfire"
        case "wind": return "mountain-wind"
        default: return soundId
        }
    }

    static let manifestPath = ["tts", "music"]

    var fileName: String { "\(id).m4a" }
}

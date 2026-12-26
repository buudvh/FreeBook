import AVFoundation
import Foundation

/// File nhạc nền người dùng thêm: `Application Support/FreeBook/TTS/Music/<tên file>` (tính vào mục "Giọng đọc & từ điển
/// TTS" của Dung lượng, không vào bản sao lưu). Cũng là nơi tra link của tiếng đóng sẵn.
enum TTSMusicLibrary {
    private static var directoryURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FreeBook/TTS/Music", isDirectory: true)
    }

    static func customSounds() -> [TTSMusicSound] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: directoryURL, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
        )) ?? []
        return files.map { TTSMusicSound.custom(fileName: $0.lastPathComponent) }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    /// `nil` ⇒ file không còn trên máy (đã xoá, hoặc cài đặt vừa khôi phục từ máy khác).
    static func url(soundId: String) -> URL? {
        guard let fileName = TTSMusicSound.customFileName(id: soundId) else {
            return Bundle.main.url(forResource: "tts-music-\(soundId)", withExtension: "caf")
        }
        let url = fileURL(fileName)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    static func title(soundId: String) -> String {
        if let fileName = TTSMusicSound.customFileName(id: soundId) {
            return TTSMusicSound.custom(fileName: fileName).title
        }
        return TTSMusicSound.builtIn.first { $0.id == soundId }?.title ?? "Nhạc nền"
    }

    /// Chép file vào kho sau khi thử mở bằng trình phát. Trùng tên thì thêm số.
    static func importFile(from source: URL) throws -> TTSMusicSound {
        let accessing = source.startAccessingSecurityScopedResource()
        defer { if accessing { source.stopAccessingSecurityScopedResource() } }
        _ = try AVAudioPlayer(contentsOf: source)
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let original = source.lastPathComponent as NSString
        var target = fileURL(original as String)
        var number = 2
        while FileManager.default.fileExists(atPath: target.path) {
            let name = "\(original.deletingPathExtension) \(number)"
            target = fileURL(original.pathExtension.isEmpty ? name : "\(name).\(original.pathExtension)")
            number += 1
        }
        try FileManager.default.copyItem(at: source, to: target)
        return TTSMusicSound.custom(fileName: target.lastPathComponent)
    }

    static func delete(_ sound: TTSMusicSound) throws {
        guard let fileName = TTSMusicSound.customFileName(id: sound.id) else { return }
        try FileManager.default.removeItem(at: fileURL(fileName))
    }

    /// Chỉ lấy phần tên cuối: id đọc từ cài đặt khôi phục không được trỏ ra ngoài thư mục.
    private static func fileURL(_ fileName: String) -> URL {
        directoryURL.appendingPathComponent((fileName as NSString).lastPathComponent)
    }
}

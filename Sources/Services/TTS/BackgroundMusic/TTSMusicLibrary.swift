import AVFoundation
import Foundation

/// File nhạc nền trên máy, trong `Application Support/FreeBook/TTS/` (tính vào mục "Giọng đọc & từ điển TTS" của Dung lượng,
/// lên Drive qua `MediaBackupCoordinator`): `Music/<tên file>` người dùng thêm, `MusicLibrary/<id>.m4a` do `TTSMusicDownloader` tải về.
enum TTSMusicLibrary {
    private static var directoryURL: URL { ttsDirectory("Music") }
    private static var downloadsURL: URL { ttsDirectory("MusicLibrary") }

    private static func ttsDirectory(_ name: String) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FreeBook/TTS/\(name)", isDirectory: true)
    }

    static func customSounds() -> [TTSMusicSound] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: directoryURL, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
        )) ?? []
        return files.map { TTSMusicSound.custom(fileName: $0.lastPathComponent) }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    static func downloadedIds() -> Set<String> {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: downloadsURL.path)) ?? []
        let onDisk = Set(names)
        return Set(TTSMusicTrack.all.filter { onDisk.contains($0.fileName) }.map(\.id))
    }

    /// Chuyển file đã kiểm vào thư mục tiếng tải về.
    static func storeDownload(_ file: URL, for track: TTSMusicTrack) throws {
        try FileManager.default.createDirectory(at: downloadsURL, withIntermediateDirectories: true)
        let target = downloadsURL.appendingPathComponent(track.fileName)
        if FileManager.default.fileExists(atPath: target.path) {
            try FileManager.default.removeItem(at: target)
        }
        try FileManager.default.moveItem(at: file, to: target)
    }

    /// `nil` ⇒ file không có trên máy (chưa tải, đã xoá, hoặc cài đặt vừa khôi phục từ máy khác).
    static func url(soundId: String) -> URL? {
        let url: URL
        if let fileName = TTSMusicSound.customFileName(id: soundId) {
            url = fileURL(fileName)
        } else if let track = TTSMusicTrack.find(soundId) {
            url = downloadsURL.appendingPathComponent(track.fileName)
        } else {
            return nil
        }
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    static func title(soundId: String) -> String {
        if let fileName = TTSMusicSound.customFileName(id: soundId) {
            return TTSMusicSound.custom(fileName: fileName).title
        }
        return TTSMusicTrack.find(soundId)?.title ?? "Nhạc nền"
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

    /// Đặt lại file tải từ Drive về, giữ nguyên tên (cài đặt nhạc nền trỏ theo tên file). Đã có file thì giữ file đang có.
    static func restoreFile(from source: URL, fileName: String) throws {
        let target = fileURL(fileName)
        guard !FileManager.default.fileExists(atPath: target.path) else { return }
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: source, to: target)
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

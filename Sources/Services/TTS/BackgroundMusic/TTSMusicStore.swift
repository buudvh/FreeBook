import Foundation

/// Lưu cài đặt nhạc nền trong `UserDefaults`: một bản chung + bản riêng của từng truyện ("Chỉ dùng cho truyện này").
/// Đổi nguồn chép theo, xoá truyện thì xoá (`BookSourceMigrator`, `BookStorageManager+SideData`).
final class TTSMusicStore: @unchecked Sendable {
    static let shared = TTSMusicStore()

    private static let commonKey = "ttsMusicConfig"
    private static let booksKey = "ttsMusicBookConfigs"

    /// Đọc-sửa-ghi từ điển theo truyện: đổi nguồn / xoá truyện chạy ngoài main.
    private let lock = NSLock()

    private init() {}

    /// Cài đặt đang áp cho truyện: bản riêng nếu có, không thì bản chung.
    func config(bookId: String) -> TTSMusicConfig {
        lock.lock()
        defer { lock.unlock() }
        var config = books[bookId] ?? common
        config.soundId = TTSMusicTrack.currentId(config.soundId)
        return config
    }

    func isBookOnly(bookId: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return books[bookId] != nil
    }

    /// Ghi vào bản đang áp cho truyện.
    func save(_ config: TTSMusicConfig, bookId: String) {
        lock.lock()
        defer { lock.unlock() }
        if books[bookId] != nil { books[bookId] = config } else { common = config }
    }

    /// Bật: cài đặt đang dùng thành của riêng truyện này và tắt nhạc ở bản chung, để truyện khác không phát theo. Tắt: cài
    /// đặt của truyện thành bản chung.
    func setBookOnly(_ isOn: Bool, bookId: String) {
        guard !bookId.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        if isOn {
            guard books[bookId] == nil else { return }
            var shared = common
            books[bookId] = shared
            shared.isEnabled = false
            common = shared
        } else if let config = books.removeValue(forKey: bookId) {
            common = config
        }
    }

    /// Đổi nguồn: truyện đích đã có bản riêng thì giữ.
    func copy(from oldBookId: String, to newBookId: String) {
        lock.lock()
        defer { lock.unlock() }
        guard let config = books[oldBookId], books[newBookId] == nil, !newBookId.isEmpty else { return }
        books[newBookId] = config
    }

    func remove(bookId: String) {
        lock.lock()
        defer { lock.unlock() }
        guard books[bookId] != nil else { return }
        books[bookId] = nil
    }

    // MARK: - Nội bộ (gọi khi đã giữ `lock`)

    private var common: TTSMusicConfig {
        get { decode(TTSMusicConfig.self, key: Self.commonKey) ?? TTSMusicConfig() }
        set { encode(newValue, key: Self.commonKey) }
    }

    private var books: [String: TTSMusicConfig] {
        get { decode([String: TTSMusicConfig].self, key: Self.booksKey) ?? [:] }
        set { encode(newValue, key: Self.booksKey) }
    }

    private func decode<T: Decodable>(_ type: T.Type, key: String) -> T? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    private func encode<T: Encodable>(_ value: T, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}

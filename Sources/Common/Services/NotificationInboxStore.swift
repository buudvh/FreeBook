import Foundation

/// Chủ sở hữu **duy nhất** của `applicationSupportDirectory/notifications.json` — nhật ký toast đã hiện.
///
/// Ghi `.atomic` để lần ghi bị cắt giữa (app bị kill) không để lại file hỏng; đọc lỗi coi như rỗng.
/// Giữ tối đa `maxRecords` dòng (drop cũ nhất) để file không phình theo thời gian.
///
/// ## Bản trong RAM của `NotificationInboxManager` là nguồn sự thật (1.3.1412)
/// Trước đây manager nạp file **bất đồng bộ** sau hai bước chờ khác lúc mở app, còn toast hiện trong khoảng đó lại đánh
/// dấu "đã nạp" ⇒ lượt nạp bị bỏ, RAM thiếu mọi dòng cũ, rồi bấm đọc / vuốt xoá ghi đè cả file bằng danh sách thiếu ⇒
/// dòng cũ mất vĩnh viễn. Nay manager đọc file **đồng bộ** ngay lúc dựng (≤ `maxRecords` dòng, vài chục KB), mọi thay
/// đổi sau đó đều trên danh sách đủ, và file chỉ còn nhận **bản chụp** kèm số thứ tự `revision`.
actor NotificationInboxStore {
    static let shared = NotificationInboxStore()

    /// Trần số dòng giữ lại; vượt thì bỏ dòng cũ nhất.
    static let maxRecords = 200

    /// Số thứ tự của bản chụp đã ghi gần nhất. Các `Task` ghi có thể vào actor lệch thứ tự tạo ⇒ bản cũ hơn thì bỏ,
    /// để một bản chụp trước khi xoá / đánh dấu đọc không đè lên bản sau.
    private var lastWrittenRevision = 0

    private init() {}

    private static var fileURL: URL {
        let paths = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
        return paths[0].appendingPathComponent("notifications.json")
    }

    /// Đọc đồng bộ toàn bộ nhật ký (mới nhất trước). Chỉ `NotificationInboxManager.init` gọi.
    static func loadFromDisk() -> [NotificationInboxRecord] {
        let url = fileURL
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let records = try decoder.decode([NotificationInboxRecord].self, from: data)
            return records.count > maxRecords ? Array(records.prefix(maxRecords)) : records
        } catch {
            AppLogger.shared.log("❌ [NotificationInboxStore] Không đọc được notifications.json: \(error.localizedDescription)")
            return []
        }
    }

    /// Ghi đè cả file bằng bản chụp `records` của manager (đã cắt theo `maxRecords`).
    func write(_ records: [NotificationInboxRecord], revision: Int) {
        guard revision > lastWrittenRevision else { return }
        lastWrittenRevision = revision
        let url = Self.fileURL
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(records)
            try data.write(to: url, options: .atomic)
        } catch {
            AppLogger.shared.log("❌ [NotificationInboxStore] Không ghi được notifications.json: \(error.localizedDescription)")
        }
    }
}

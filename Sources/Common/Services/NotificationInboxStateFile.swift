import Foundation

/// Chủ **duy nhất** của thư mục `applicationSupportDirectory/notification_inbox/`: các file JSON vài trăm byte giữ
/// trạng thái những dòng của màn Thông báo **không** có nguồn trên đĩa nào khác — dòng sao lưu / khôi phục, dòng tải
/// model, trạng thái lỗi / đang chạy của Gộp VietPhrase và Phiên âm lại, dấu lượt nhập truyện đang chạy.
///
/// Anh Bửu 2026-12-23: "giờ ko lưu ram nữa, anh muốn xem được mọi thứ kể cả khi tắt app mở lại" — thay quyết định
/// 2026-10-07 (dòng tiến độ / dòng kết quả chỉ sống trong phiên). Lượt đang chạy mà app tắt ⇒ lần mở sau hiện thành
/// dòng lỗi `interruptedMessage`, cùng cách `DownloadManager.initialize` làm với tác vụ tải.
///
/// ## Vì sao file riêng, không `UserDefaults`
/// `BackupSettingsArchiver` sao lưu mọi khoá `UserDefaults` không bị chặn ⇒ trạng thái tạm của máy này sẽ theo bản
/// sao lưu sang máy khác. Thư mục này không nằm trong bản sao lưu.
///
/// ## Đọc / ghi
/// - Đọc đồng bộ: file nhỏ, chỉ đọc lúc dựng singleton chủ của nó.
/// - Ghi trên **một** hàng đợi nối tiếp ⇒ thứ tự ghi = thứ tự gọi, bản gọi sau cùng luôn thắng; `.atomic` để app bị
///   kill giữa lúc ghi không để lại file hỏng. Chủ của từng file chỉ ghi lúc **đổi trạng thái** (bắt đầu / xong / lỗi /
///   bỏ qua), không ghi theo nhịp tiến độ.
enum NotificationInboxStateFile {
    /// Trạng thái gọn của một tác vụ nền có thẻ ở màn Thông báo (Gộp VietPhrase, Phiên âm lại, nhập truyện). Lượt
    /// thành công không cần bản ghi: kết quả đã nằm trên đĩa (file gộp / plist kết quả) hoặc trong nhật ký toast.
    struct TaskStatus: Codable, Equatable {
        enum Kind: String, Codable {
            case running
            case failed
        }

        var kind: Kind
        /// Tên việc (nhập truyện: tên truyện). Rỗng khi chủ file tự biết tên.
        var title: String = ""
        var message: String = ""
        var date: Date = Date()
    }

    /// Lời của dòng lỗi dựng lại từ một lượt còn "đang chạy" lúc app tắt.
    static let interruptedMessage = "Bị dừng giữa chừng vì app đã tắt"

    static let directoryName = "notification_inbox"

    private static let queue = DispatchQueue(label: "freebook.notification-inbox-state", qos: .utility)

    static func load<Value: Decodable>(_ type: Value.Type, name: String) -> Value? {
        // `sync` trên chính hàng đợi ghi: lượt ghi còn xếp hàng (nếu có) xong trước rồi mới đọc.
        queue.sync { () -> Value? in
            let url = fileURL(name)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            do {
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601
                return try decoder.decode(type, from: Data(contentsOf: url))
            } catch {
                AppLogger.shared.log("❌ [InboxState] Không đọc được \(name).json: \(error.localizedDescription)")
                return nil
            }
        }
    }

    static func save<Value: Encodable>(_ value: Value, name: String) {
        let data: Data
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            data = try encoder.encode(value)
        } catch {
            AppLogger.shared.log("❌ [InboxState] Không mã hoá được \(name).json: \(error.localizedDescription)")
            return
        }
        queue.async {
            let url = fileURL(name)
            do {
                try FileManager.default.createDirectory(
                    at: url.deletingLastPathComponent(), withIntermediateDirectories: true
                )
                try data.write(to: url, options: .atomic)
            } catch {
                AppLogger.shared.log("❌ [InboxState] Không ghi được \(name).json: \(error.localizedDescription)")
            }
        }
    }

    static func remove(name: String) {
        queue.async {
            let url = fileURL(name)
            guard FileManager.default.fileExists(atPath: url.path) else { return }
            try? FileManager.default.removeItem(at: url)
        }
    }

    private static func fileURL(_ name: String) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(directoryName, isDirectory: true)
            .appendingPathComponent("\(name).json")
    }
}

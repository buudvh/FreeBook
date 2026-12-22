import Foundation

/// Một file phụ của Lọc name local ghim trên kho dữ liệu app (`AppDataRepository`): ghim **commit + sha256 + kích thước** —
/// đổi file trong kho ⇒ đổi cả ba. Dùng cho mô hình đoán tên Latin (`LocalNameFilterLatinModelStore`, thư mục
/// `name-filter/lac/`) và bảng tên Nhật (`LocalNameFilterJapaneseNamesStore`, thư mục `name-filter/`, 1.3.1256).
///
/// Trên máy: thư mục của `LACModelStore` (`Application Support/translate/LAC/` ⇒ màn Dung lượng tính vào "Từ điển & dịch",
/// sao lưu từ điển không mang theo; `LACModelStore.removeAll()` xoá theo ⇒ lượt sau tải lại). Không dùng đuôi `.partial`
/// (Dọn rác coi là rác): tải vào RAM, kiểm kích thước + sha256 rồi ghi `.atomic`.
struct LACPinnedFile: Sendable {
    let fileName: String
    /// Thư mục trong kho (không có `/` cuối).
    let directory: String
    /// Commit của kho chứa đúng bản file này.
    let revision: String
    let sha256: String
    let byteCount: Int64
    /// Tên trong log ("mô hình đoán tên Latin").
    let label: String

    var url: URL? {
        AppDataRepository.url(path: "\(directory)/\(fileName)", revision: revision)
    }

    /// Phiên riêng có hạn **tổng** (`timeoutIntervalForResource`): `URLRequest.timeoutInterval` chỉ là hạn im lặng giữa hai
    /// lần nhận dữ liệu — mạng nhỏ giọt thì lượt lọc đứng mãi ở "Nạp model…".
    static func session(timeout: TimeInterval) -> URLSession {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout
        return URLSession(configuration: configuration)
    }

    /// Nội dung file đã kiểm (kích thước + sha256): đọc trên máy, thiếu / lệch ⇒ tải về rồi ghi lại. Ném
    /// `LACModelError.downloadFailed` / `.invalidFiles`, hoặc `CancellationError`.
    func loadData(session: URLSession) async throws -> Data {
        let store: LACModelStore
        do {
            store = try LACModelStore()
        } catch {
            throw LACModelError.invalidFiles("không tạo được thư mục model")
        }
        let destination = store.url(for: fileName)
        if LACModelStore.fileSize(at: destination) == byteCount,
           let data = try? Data(contentsOf: destination), LACModelStore.sha256Hex(of: data) == sha256 {
            return data
        }

        let data = try await download(session: session)
        do {
            try store.validatePathSafety(for: destination)
            // `fileName` có thể kèm thư mục con (`ner.mlpackage/Data/…`).
            try FileManager.default.createDirectory(
                at: destination.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try data.write(to: destination, options: .atomic)
            AppLogger.shared.log("🔎 [LọcName] Đã tải \(label) (\(data.count) byte)")
        } catch {
            // Đã có dữ liệu đúng sha trong RAM ⇒ lượt này vẫn dùng được; lượt sau tải lại.
            AppLogger.shared.log("❌ 🔎 [LọcName] Không lưu được \(fileName): \(error.localizedDescription)")
        }
        return data
    }

    private func download(session: URLSession) async throws -> Data {
        guard let url else { throw LACModelError.downloadFailed("URL hỏng: \(fileName)") }
        var request = URLRequest(url: url)
        request.timeoutInterval = session.configuration.timeoutIntervalForRequest
        let result: (Data, URLResponse)
        do {
            result = try await session.data(for: request)
        } catch {
            if error is CancellationError || Task.isCancelled || (error as? URLError)?.code == .cancelled {
                throw CancellationError()
            }
            throw LACModelError.downloadFailed("\(fileName): \(error.localizedDescription)")
        }
        let (data, response) = result
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw LACModelError.downloadFailed("\(fileName): HTTP \(http.statusCode)")
        }
        guard Int64(data.count) == byteCount, LACModelStore.sha256Hex(of: data) == sha256 else {
            throw LACModelError.downloadFailed("\(fileName) không khớp bản ghim")
        }
        return data
    }
}

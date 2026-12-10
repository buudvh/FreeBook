import Foundation

/// Cửa vào duy nhất của bảng tên Nhật (`LocalNameFilterJapaneseNames`) từ 1.3.1256 — thay `LocalNameFilterJapaneseNames
/// .shared` (đọc đồng bộ từ bundle) khi bảng chuyển lên kho dữ liệu app (`LocalNameFilterJapaneseNamesStore`): tải lần đầu
/// cần, đọc + dựng bảng **một lần mỗi phiên app** rồi giữ (như `static let shared` cũ — nút "Nhật" của màn Sửa từ gọi lại
/// nhiều lần), gộp các lượt nạp trùng.
///
/// Lượt nạp chạy ở task tách riêng nên một người gọi bị huỷ không làm hỏng lượt của người khác; người gọi bị huỷ vẫn chờ tới
/// khi lượt đó xong (file ~1 MB, hết hạn 45 s) rồi tự kiểm `Task.isCancelled`. Lỗi không nhớ: lần gọi sau thử lại.
actor LocalNameFilterJapaneseNamesGate {
    static let shared = LocalNameFilterJapaneseNamesGate()

    private var cached: LocalNameFilterJapaneseNames?
    private var inFlight: Task<LocalNameFilterJapaneseNames, Error>?

    private init() {}

    /// Bảng đã kiểm sha256. Ném lỗi của `LocalNameFilterJapaneseNamesStore.loadData`, `LACModelError.invalidFiles` khi sai
    /// định dạng, hoặc `CancellationError`.
    func table() async throws -> LocalNameFilterJapaneseNames {
        if let cached { return cached }
        if let inFlight { return try await inFlight.value }
        let task = Task.detached(priority: .userInitiated) { () async throws -> LocalNameFilterJapaneseNames in
            let started = Date()
            let data = try await LocalNameFilterJapaneseNamesStore.loadData()
            guard let table = LocalNameFilterJapaneseNames.parse(data) else {
                throw LACModelError.invalidFiles("\(LocalNameFilterJapaneseNamesStore.fileName) sai định dạng (cần format "
                    + "\(LocalNameFilterJapaneseNames.supportedFormat))")
            }
            AppLogger.shared.log("🔎 [LọcName] Nạp bảng tên Nhật \(Int(Date().timeIntervalSince(started) * 1_000)) ms "
                + "(\(table.surnames.count) họ · \(table.given.count) tên · \(table.chars.count) chữ)")
            return table
        }
        inFlight = task
        defer { inFlight = nil }
        let table = try await task.value
        cached = table
        return table
    }

    /// Như `table()` cho chỗ chỉ cần "có hay không": lỗi ⇒ log ❌ kèm `context` rồi `nil`; huỷ ⇒ `nil`, không log.
    func tableOrNil(context: String) async -> LocalNameFilterJapaneseNames? {
        do {
            return try await table()
        } catch is CancellationError {
            return nil
        } catch {
            if !Task.isCancelled {
                AppLogger.shared.log("❌ [LọcName] \(context): không có bảng tên Nhật — \(error.localizedDescription)")
            }
            return nil
        }
    }
}

import Combine
import Foundation

/// Trạng thái + hành động hậu-gộp cho mục "Gộp VietPhrase" ở màn **Thông báo**.
///
/// Nguồn sự thật của trạng thái là **file kết quả trên đĩa** (`VietPhraseMerged.txt`), không phải biến
/// trong RAM: nhờ vậy mục thông báo vẫn còn sau khi tắt app và người dùng luôn thấy đúng thứ đang nằm trên máy.
///
/// Hai trạng thái **không** suy được từ file — đang chạy và lỗi — ghi vào `notification_inbox/merge_vietphrase.json`
/// (`NotificationInboxTaskStatusSlot`, 1.3.1412): lỗi còn nguyên sau khi mở lại app tới khi thử lại / "Bỏ qua"; lượt đang chạy
/// mà app tắt hiện lại thành lỗi "Bị dừng giữa chừng vì app đã tắt".
///
/// Luồng (1.3.1216, anh Bửu: "khi bấm gộp từ điển hãy tự động nhập vào vp mới luôn giúp tôi, nhớ có cơ chế rollback nếu
/// lỗi"): **Gộp** → sinh `VietPhraseMerged.txt` → **tự nhập** vào VietPhrase gốc (`importMergedResult`, qua hàng đợi
/// `GlobalDictionaryEditor` ⇒ `DictionaryMergeImporter`: sao lưu, dựng file tạm, kiểm số từ, lỗi thì khôi phục) → xoá
/// file gộp. Nhập lỗi ⇒ file gộp **giữ lại**, mục ở màn Thông báo còn "Nhập vào VietPhrase" (thử lại) / "Xuất file" /
/// "Bỏ qua". Trước 1.3.1216 (từ 2026-09-30) Gộp chỉ sinh file, người dùng tự bấm nhập ở Thông báo.
@MainActor
final class DictionaryMergeTask: ObservableObject {
    static let shared = DictionaryMergeTask()

    /// Bản tóm tắt lượt gộp gần nhất nay nằm ở **file meta kèm theo** (`VietPhraseMerged.meta.json`) —
    /// xem `DictionaryMergeService.Meta`. Trước đây nó ở `UserDefaults` nhưng lại **không** được nối vào
    /// `resultRecordCount`, nên nhánh đọc-parse `VietPhraseMerged.txt` vẫn còn và làm đơ app sau restart.
    /// File meta là nguồn sự thật duy nhất, đúng tinh thần "nguồn sự thật là file trên đĩa" của type này.
    enum Phase: Equatable {
        case idle
        /// Cả gộp (0…`mergeShare`) lẫn nhập vào VietPhrase (phần còn lại).
        case running(progress: Double)
        case ready(recordCount: Int)
        /// Gộp + nhập xong: VietPhrase mới có `count` từ.
        case imported(count: Int)
        case failed(message: String)
    }

    /// Phần thanh tiến độ dành cho bước gộp; phần còn lại là bước nhập.
    static let mergeShare = 0.5

    /// Kết quả một lượt vừa xong / vừa lỗi **trong phiên này**, để màn gốc (`dictionaryMergeToast()`) hiện toast — Service
    /// không gọi `ToastManager`. Trạng thái dựng lại lúc mở app không phát notice.
    struct Notice: Equatable {
        let id = UUID()
        let message: String
        let isError: Bool
    }

    @Published private(set) var phase: Phase = .idle {
        didSet { inboxStatus.update(currentInboxStatus) }
    }
    @Published private(set) var lastNotice: Notice?
    private var inboxStatus = NotificationInboxTaskStatusSlot(name: "merge_vietphrase")
    /// Đang chạy `importMergedResult` (chặn bấm "Nhập vào VietPhrase" lặp).
    @Published private(set) var isImporting = false
    @Published private(set) var lastOutcome: DictionaryMergeService.Outcome?
    /// Thời điểm bắt đầu lượt gộp gần nhất — dùng để xếp mục thông báo vào đúng ngày khi chưa có file.
    @Published private(set) var startedAt: Date?
    /// Số liệu đọc từ file meta kèm theo. `nil` = chưa có meta (file `.txt` từ bản cũ, hoặc chưa gộp lần nào).
    @Published private(set) var meta: DictionaryMergeService.Meta?

    private init() {
        // Dọn khoá `UserDefaults` của bản cũ (số liệu nay nằm ở file meta kèm theo).
        UserDefaults.standard.removeObject(forKey: "vietPhraseMergeSummary")
        refreshFromDisk()
        restoreInboxStatus()
    }

    /// Phần của `phase` cần file trạng thái riêng; các pha khác suy được từ file gộp trên đĩa.
    private var currentInboxStatus: NotificationInboxStateFile.TaskStatus? {
        switch phase {
        case .running:
            return NotificationInboxStateFile.TaskStatus(kind: .running, date: startedAt ?? .distantPast)
        case .failed(let message):
            return NotificationInboxStateFile.TaskStatus(kind: .failed, message: message, date: startedAt ?? .distantPast)
        case .idle, .ready, .imported:
            return nil
        }
    }

    /// Gọi một lần trong `init`, sau `refreshFromDisk`: lỗi của lượt trước thắng `.ready` (file gộp còn đó thì mục vẫn có
    /// nút "Nhập vào VietPhrase" để thử lại).
    private func restoreInboxStatus() {
        guard let saved = inboxStatus.restore() else { return }
        startedAt = saved.date
        phase = .failed(message: saved.message)
    }

    func clearNotice() {
        lastNotice = nil
    }

    var mergedFileURL: URL { DictionaryMergeService.mergedFileURL() }

    /// Số liệu để vẽ chip: ưu tiên `lastOutcome` (vừa gộp xong trong phiên này ⇒ chip hiện **ngay**, không
    /// phải chờ đọc lại file), rồi tới file meta. Cả hai đều **thuần RAM** sau lượt `refreshFromDisk`.
    var summaryCounts: (base: Int, custom: Int, deleted: Int)? {
        if let lastOutcome {
            return (lastOutcome.baseCount, lastOutcome.customCount, lastOutcome.deletedCount)
        }
        guard let meta else { return nil }
        return (meta.baseCount, meta.customCount, meta.deletedCount)
    }

    /// Tổng số dòng của file kết quả — **không** đọc `VietPhraseMerged.txt` (xem doc `Meta`).
    var resultRecordCount: Int {
        if let lastOutcome { return lastOutcome.totalCount }
        return meta?.totalCount ?? 0
    }

    /// `true` khi có file kết quả nhưng **không** đọc được meta (file `.txt` sinh từ bản app cũ).
    /// View dùng cờ này để hiện dòng phụ "Số liệu chưa có — gộp lại để cập nhật".
    var isMetaMissing: Bool { hasResult && meta == nil }

    var hasResult: Bool { FileManager.default.fileExists(atPath: mergedFileURL.path) }

    var isRunning: Bool {
        if case .running = phase { return true }
        return false
    }

    var isFailed: Bool {
        if case .failed = phase { return true }
        return false
    }

    /// Mục thông báo có nên hiện không: đang chạy, có file kết quả, hoặc vừa lỗi.
    var isVisible: Bool {
        if isRunning || hasResult { return true }
        if case .failed = phase { return true }
        return false
    }

    /// Thời điểm dùng để nhóm theo ngày ở màn Thông báo — đọc từ meta (`createdAt`), **không** gọi
    /// `attributesOfItem` mỗi lần render như trước.
    var displayDate: Date {
        meta?.createdAt ?? startedAt ?? Date()
    }

    /// Tiến độ 0…1 khi đang gộp, `nil` khi không chạy — để View vẽ `ProgressView` mà không phải
    /// pattern-match `phase` ngay trong `ViewBuilder`.
    var runningProgress: Double? {
        if case .running(let progress) = phase { return progress }
        return nil
    }

    var statusText: String {
        switch phase {
        case .idle:
            return hasResult ? "Có file gộp chờ xử lý" : "Chưa gộp"
        case .running(let progress):
            return "Đang gộp… \(Int((progress * 100).rounded()))%"
        case .ready(let count):
            return "Xong: \(count) từ"
        case .imported(let count):
            return "Đã nhập \(count) từ vào VietPhrase"
        case .failed(let message):
            return message
        }
    }

    // MARK: - Đọc lại từ đĩa

    /// Đọc lại trạng thái từ **đĩa**. Gọi ở `init` và sau mỗi thao tác đổi file.
    ///
    /// Nay chỉ đọc **file meta vài trăm byte** (thay vì parse cả `VietPhraseMerged.txt`) nên chạy thẳng trên
    /// `MainActor` là an toàn — kể cả trong `init` của singleton, chỗ từng chặn main lúc mở app.
    func refreshFromDisk() {
        meta = DictionaryMergeService.loadMeta()
        // Đang gộp / đang nhập (1.3.1216: file gộp có trên đĩa suốt bước nhập) ⇒ giữ trạng thái đang chạy.
        // Đang lỗi ⇒ giữ lời lỗi: mở màn Từ điển từng đổi nó thành "Xong" vì file gộp vẫn còn (1.3.1412).
        guard !isRunning, !isFailed else { return }
        guard hasResult else {
            if case .ready = phase { phase = .idle }
            return
        }
        phase = .ready(recordCount: resultRecordCount)
    }

    // MARK: - Gộp

    func startMerge() {
        guard !isRunning else { return }
        startedAt = Date()
        phase = .running(progress: 0)

        // Closure tiến độ phải `@Sendable` vì nó chạy trong `Task.detached`; nó **không** capture `self`
        // mà đi qua singleton để mọi cập nhật state đều nằm trên `MainActor`.
        let share = Self.mergeShare
        let progressHandler: @Sendable (Double) -> Void = { fraction in
            Task { @MainActor in
                DictionaryMergeTask.shared.updateProgress(fraction * share)
            }
        }

        Task.detached(priority: .utility) {
            var outcome: DictionaryMergeService.Outcome?
            var failureMessage: String?
            do {
                outcome = try DictionaryMergeService.merge(progress: progressHandler)
            } catch {
                failureMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
            await MainActor.run {
                DictionaryMergeTask.shared.finish(outcome: outcome, failureMessage: failureMessage)
            }
            guard outcome != nil else { return }
            await DictionaryMergeTask.shared.importMergedResult()
        }
    }

    /// Dòng chú thích dưới thanh tiến độ (màn Thông báo).
    var runningNote: String? {
        guard let progress = runningProgress else { return nil }
        return progress < Self.mergeShare
            ? "Đọc từ điển gốc · chưa ghi gì lên đĩa"
            : "Nhập vào VietPhrase · có sao lưu, lỗi thì tự khôi phục"
    }

    fileprivate func updateProgress(_ fraction: Double) {
        guard case .running = phase else { return }
        phase = .running(progress: fraction)
    }

    fileprivate func finish(outcome: DictionaryMergeService.Outcome?, failureMessage: String?) {
        if let outcome {
            lastOutcome = outcome
            // Meta đã được `DictionaryMergeService.merge` ghi cùng lượt; đọc lại để state khớp đĩa.
            meta = DictionaryMergeService.loadMeta()
            // Còn bước nhập (`importMergedResult`) ngay sau ⇒ giữ trạng thái đang chạy.
            phase = .running(progress: Self.mergeShare)
        } else {
            fail(failureMessage ?? "Gộp thất bại.", announces: true)
        }
    }

    private func fail(_ message: String, announces: Bool) {
        phase = .failed(message: message)
        if announces { lastNotice = Notice(message: message, isError: true) }
    }

    // MARK: - Hậu gộp

    /// Nhập file gộp vào **từ điển VietPhrase gốc** rồi xoá lớp sửa đổi Chung — tự chạy ngay sau khi gộp xong, và là nút
    /// "Nhập vào VietPhrase" (thử lại) ở màn Thông báo khi lượt tự nhập lỗi. Đi qua hàng đợi ghi từ điển gốc
    /// (`GlobalDictionaryEditor`) ⇒ `DictionaryMergeImporter` (sao lưu, file tạm, kiểm số từ, lỗi ⇒ khôi phục bản cũ).
    /// Thành công ⇒ xoá file gộp + meta, `phase = .imported`; lỗi ⇒ giữ file gộp, `phase = .failed`.
    ///
    /// `announcesFailure: false` khi bấm từ chính màn Thông báo: lỗi đã hiện đỏ ngay tại mục, toast chỉ thêm một dòng trùng.
    func importMergedResult(announcesFailure: Bool = true) async {
        let url = mergedFileURL
        guard !isImporting else { return }
        guard FileManager.default.fileExists(atPath: url.path) else {
            fail("Không thấy file gộp để nhập.", announces: announcesFailure)
            return
        }
        isImporting = true
        // File gộp còn từ phiên trước ⇒ chưa có mốc bắt đầu của phiên này.
        if startedAt == nil { startedAt = Date() }
        defer { isImporting = false }
        let expected = lastOutcome?.totalCount ?? meta?.totalCount
        let share = Self.mergeShare
        phase = .running(progress: share)
        let progress: @Sendable (Double) -> Void = { fraction in
            Task { @MainActor in
                DictionaryMergeTask.shared.updateProgress(share + (1 - share) * fraction)
            }
        }
        do {
            let count = try await GlobalDictionaryEditor.shared.importMergedVietPhrase(
                from: url, expectedCount: expected, progress: progress
            )
            try? FileManager.default.removeItem(at: url)
            // Xoá meta **cùng lượt** với file kết quả — không để meta mồ côi.
            DictionaryMergeService.deleteMeta()
            lastOutcome = nil
            meta = nil
            phase = .imported(count: count)
            let words = count.formatted(.number.locale(Locale(identifier: "vi_VN")))
            lastNotice = Notice(message: "Đã gộp và nhập \(words) từ vào VietPhrase", isError: false)
        } catch {
            fail((error as? LocalizedError)?.errorDescription ?? error.localizedDescription, announces: announcesFailure)
        }
    }

    /// Bỏ file kết quả (không đụng từ điển gốc lẫn custom).
    func discardResult() {
        guard !isImporting else { return }
        try? FileManager.default.removeItem(at: mergedFileURL)
        DictionaryMergeService.deleteMeta()
        lastOutcome = nil
        meta = nil
        phase = .idle
    }
}

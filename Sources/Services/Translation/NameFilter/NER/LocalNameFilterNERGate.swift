import CoreML
import Foundation

/// Cửa vào duy nhất của model NER (`LocalNameFilterNERModel`): tải gói Core ML lần đầu, **biên dịch một lần** rồi dùng lại
/// bản `.mlmodelc`, nạp, tự kiểm với mẫu golden — **một lần mỗi phiên app** (lượt sau lấy bản đã nạp), gộp các lượt nạp
/// trùng. Khuôn `LocalNameFilterJapaneseNamesGate`.
///
/// - Tải: `LocalNameFilterNERStore` (~33 MB, ghim commit + sha256) vào `translate/LAC/ner.mlpackage/`; biên dịch xong gói bị
///   xoá, chỉ giữ `ner-<sha>.mlmodelc` (cùng cỡ). File lỗi / sai sha ⇒ `LACModelError`, huỷ ⇒ `CancellationError`.
/// - Tự kiểm (`ner_golden.json`, 47 câu tự viết — không có chữ truyện): tokenizer phải ra **đúng từng id** của bản Python và
///   nhãn token khớp ≥ 97 % so với PyTorch fp32 (bản bảng màu 8 bit đo được 99,96 %) ⇒ lệch thì `selfCheckFailed`, bộ lọc
///   bỏ NER (log ❌).
/// - Phòng treo máy: dấu "đang nạp" ghi trước khi tạo model, xoá sau khi tự kiểm xong. Còn dấu lúc nạp lần sau (app chết
///   giữa chừng — Neural Engine biên dịch lỗi trên vài máy) ⇒ nạp bằng CPU từ đó về sau (`forceCPUKey`).
actor LocalNameFilterNERGate {
    static let shared = LocalNameFilterNERGate()

    private var cached: LocalNameFilterNERModel?
    private var inFlight: Task<LocalNameFilterNERModel, Error>?

    // Khoá viết hoa chữ đầu: `BackupSettingsArchiver` chỉ gói khoá chữ thường, dấu này không được khôi phục sang máy khác.
    private static let loadingMarker = "LocalNameFilterNERLoading"
    private static let forceCPUKey = "LocalNameFilterNERForceCPU"
    private static let minimumTagAgreement = 0.97

    private init() {}

    /// Model đã nạp + tự kiểm. Ném `LACModelError` (`downloadFailed` / `invalidFiles` / `selfCheckFailed`) hoặc
    /// `CancellationError`.
    func model() async throws -> LocalNameFilterNERModel {
        if let cached { return cached }
        if let inFlight { return try await inFlight.value }
        let task = Task.detached(priority: .userInitiated) { () async throws -> LocalNameFilterNERModel in
            try await Self.load()
        }
        inFlight = task
        defer { inFlight = nil }
        let loaded = try await task.value
        cached = loaded
        return loaded
    }

    // MARK: - Nạp

    private static func load() async throws -> LocalNameFilterNERModel {
        let started = Date()
        let session = LocalNameFilterNERStore.downloadSession
        let vocabularyData = try await LocalNameFilterNERStore.vocabularyFile.loadData(session: session)
        guard let vocabularyText = String(data: vocabularyData, encoding: .utf8),
              let tokenizer = LocalNameFilterNERTokenizer(
                  vocabularyText: vocabularyText, expectedCount: LocalNameFilterNERStore.vocabularyCount
              ) else {
            throw LACModelError.invalidFiles("\(LocalNameFilterNERStore.vocabularyFile.fileName) sai định dạng")
        }
        let goldenData = try await LocalNameFilterNERStore.goldenFile.loadData(session: session)
        let compiled = try await compiledModelURL(session: session)
        try Task.checkCancellation()

        let defaults = UserDefaults.standard
        if defaults.bool(forKey: loadingMarker) {
            defaults.set(true, forKey: forceCPUKey)
            AppLogger.shared.log("❌ 🧠 [NER] Lần nạp trước chưa xong (app chết giữa chừng) — từ nay chạy bằng CPU")
        }
        defaults.set(true, forKey: loadingMarker)
        defer { defaults.removeObject(forKey: loadingMarker) }

        let configuration = MLModelConfiguration()
        configuration.computeUnits = defaults.bool(forKey: forceCPUKey) ? .cpuOnly : .cpuAndNeuralEngine
        let mlModel: MLModel
        do {
            mlModel = try MLModel(contentsOf: compiled, configuration: configuration)
        } catch {
            // Bản biên dịch hỏng / không hợp máy: xoá để lượt sau biên dịch lại từ gói.
            try? FileManager.default.removeItem(at: compiled)
            throw LACModelError.invalidFiles("không nạp được model nhận tên (\(error.localizedDescription))")
        }
        let model = LocalNameFilterNERModel(model: mlModel, tokenizer: tokenizer)
        try selfCheck(model, golden: goldenData)
        let units = configuration.computeUnits == .cpuOnly ? "CPU" : "CPU + Neural Engine"
        AppLogger.shared.log("🧠 [NER] Nạp model nhận tên \(Int(Date().timeIntervalSince(started) * 1_000)) ms (\(units))")
        return model
    }

    /// Thư mục `.mlmodelc` đã biên dịch; chưa có ⇒ tải gói, biên dịch, chuyển vào, xoá gói + bản biên dịch cũ.
    private static func compiledModelURL(session: URLSession) async throws -> URL {
        let store: LACModelStore
        do {
            store = try LACModelStore()
        } catch {
            throw LACModelError.invalidFiles("không tạo được thư mục model")
        }
        let compiled = store.url(for: LocalNameFilterNERStore.compiledName)
        if FileManager.default.fileExists(atPath: compiled.path) { return compiled }

        for file in LocalNameFilterNERStore.packageFiles {
            try Task.checkCancellation()
            _ = try await file.loadData(session: session)
        }
        let package = store.url(for: LocalNameFilterNERStore.packageName)
        let started = Date()
        let temporary: URL
        do {
            temporary = try await MLModel.compileModel(at: package)
        } catch {
            // Gói hỏng (sha đã kiểm nên hiếm): xoá để lượt sau tải lại.
            try? FileManager.default.removeItem(at: package)
            throw LACModelError.invalidFiles("không biên dịch được model nhận tên (\(error.localizedDescription))")
        }
        do {
            try store.validatePathSafety(for: compiled)
            removeStaleCompiled(in: store, keeping: compiled)
            try FileManager.default.moveItem(at: temporary, to: compiled)
            try? FileManager.default.removeItem(at: package)
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            throw LACModelError.downloadFailed("không lưu được model nhận tên đã biên dịch (\(error.localizedDescription))")
        }
        AppLogger.shared.log("🧠 [NER] Biên dịch model nhận tên \(Int(Date().timeIntervalSince(started) * 1_000)) ms")
        return compiled
    }

    private static func removeStaleCompiled(in store: LACModelStore, keeping keep: URL) {
        let urls = (try? FileManager.default.contentsOfDirectory(at: store.directory, includingPropertiesForKeys: nil)) ?? []
        for url in urls where url.lastPathComponent.hasPrefix("ner-") && url.pathExtension == "mlmodelc" && url != keep {
            try? store.validatePathSafety(for: url)
            try? FileManager.default.removeItem(at: url)
        }
    }

    // MARK: - Tự kiểm

    private static func selfCheck(_ model: LocalNameFilterNERModel, golden: Data) throws {
        guard let root = (try? JSONSerialization.jsonObject(with: golden)) as? [String: Any],
              let cases = root["cases"] as? [[String: Any]], !cases.isEmpty else {
            throw LACModelError.invalidFiles("\(LocalNameFilterNERStore.goldenFile.fileName) sai định dạng")
        }
        var agree = 0
        var total = 0
        for (index, item) in cases.enumerated() {
            guard let text = item["text"] as? String, let ids = item["ids"] as? [Int], let tags = item["tags"] as? [Int] else {
                throw LACModelError.invalidFiles("\(LocalNameFilterNERStore.goldenFile.fileName) sai định dạng")
            }
            let encoding = model.tokenizer.encode(text)
            guard encoding.ids.map(Int.init) == ids else {
                throw LACModelError.selfCheckFailed("tokenizer lệch id ở câu \(index + 1)")
            }
            guard let predicted = model.tags(of: encoding), predicted.count == tags.count else {
                throw LACModelError.selfCheckFailed("model không chạy được câu \(index + 1)")
            }
            for (left, right) in zip(predicted, tags) where left == right { agree += 1 }
            total += tags.count
        }
        let ratio = total > 0 ? Double(agree) / Double(total) : 0
        guard ratio >= minimumTagAgreement else {
            throw LACModelError.selfCheckFailed("nhãn khớp \(String(format: "%.1f", ratio * 100)) % < \(Int(minimumTagAgreement * 100)) %")
        }
    }
}

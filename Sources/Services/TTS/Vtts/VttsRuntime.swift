import CVTTS
import Foundation

/// Giữ handle C của vtts (`vtts_bridge`, gói `Vendor/vtts`) theo giọng và chạy **mọi** lượt gọi C trên **một** hàng
/// đợi nối tiếp.
///
/// ## Vì sao một hàng đợi cho cả hai giọng
/// Front-end chữ của vtts dùng mảng `static` toàn cục (`v2_sentence` trong `vtts_text.c`) và runtime có setter toàn cục
/// (`vtts_set_fast_scratch`, `vtts_set_out_stage`) ⇒ hai lượt chạy song song — kể cả trên hai handle khác nhau — làm
/// hỏng dữ liệu. Handle chỉ được tra / tạo / nhả **bên trong** hàng đợi: tra trước rồi mới dispatch thì một lượt
/// `releaseAll()` chen vào giữa thành use-after-free. `PiperSynthesisCoordinator` vốn đã cho mỗi lúc một lượt tổng
/// hợp; hàng đợi ở đây chặn thêm các lối không qua coordinator (nạp trước giọng, nhả handle).
///
/// ## Bộ nhớ
/// Model (2,6 MB) + VLEX (1,9 MB) được mmap chỉ đọc (trang sạch theo file — iOS tự nhả khi thiếu RAM, hai giọng dùng
/// chung trang VLEX); mỗi handle thêm ~160 KB heap (workspace front-end). Arena tổng hợp cấp theo lượt rồi trả ngay.
final class VttsRuntime: @unchecked Sendable {
    static let shared = VttsRuntime()

    /// Thư mục con trong bundle — folder resource `Vendor/vtts/assets/vtts` của `project.yml`.
    static let assetSubdirectory = "vtts"
    static let lexiconFileName = "lex_en.bin"

    /// Kết quả một lượt: PCM mono float [-1, 1] (đã nối các chunk front-end, giữa hai chunk 150 ms im lặng), tần số
    /// của model, số chunk front-end, thời gian chạy trong C, số lượt ép đọc tiếng Việt (`VttsLanguageRuns`).
    struct Output {
        let samples: [Float]
        let sampleRate: Int
        let chunkCount: Int
        let runMs: Double
        let forcedVietnameseRuns: Int
    }

    enum Failure: LocalizedError {
        case missingAssets
        case voiceFileMissing(voice: String)
        case loadFailed(voice: String, code: Int32, name: String)
        case synthesisFailed(code: Int32, name: String, vttsError: Int32)

        var errorDescription: String? {
            switch self {
            case .missingAssets:
                return "Bản build thiếu tài sản vtts (thư mục vtts/ trong ứng dụng)."
            case let .voiceFileMissing(voice):
                return "Không thấy file giọng vtts \(voice) — có thể đã bị xoá."
            case let .loadFailed(voice, code, name):
                return "Không nạp được giọng vtts \(voice) (lỗi \(code) \(name))."
            case let .synthesisFailed(code, name, vttsError):
                return "vtts tổng hợp lỗi \(code) \(name) (mã vtts \(vttsError))."
            }
        }
    }

    /// Kết quả nạp thử một file model lạ (`validateModel`, lúc nhập giọng).
    struct ModelCheck: Sendable {
        let sampleRate: Int
        let tokenSet: String
        let bytes: Int64
    }

    private let queue = DispatchQueue(label: "com.raikiri1498.FreeBook.vtts.runtime", qos: .userInitiated)
    /// Chỉ đọc / ghi trên `queue`. Khoá = `VttsVoice.id` (giọng có sẵn, tải thêm lẫn tự nhập).
    private var handles: [String: OpaquePointer] = [:]

    private init() {}

    /// File model của giọng: giọng có sẵn ⇒ bundle; giọng tải thêm ⇒ `FreeBook/TTS/VttsDownloads/`; giọng tự nhập ⇒
    /// `FreeBook/TTS/Vtts/` (hai loại sau chỉ khi file còn).
    static func modelURL(for voice: VttsVoice) -> URL? {
        switch voice.source {
        case .bundled(let fileName):
            return Bundle.main.url(forResource: fileName, withExtension: nil, subdirectory: assetSubdirectory)
        case .downloadable:
            guard let url = VttsVoiceDownloadRepository.fileURL(for: voice),
                  FileManager.default.fileExists(atPath: url.path) else { return nil }
            return url
        case .imported(let fileName):
            guard let url = VttsImportedVoiceRepository.fileURL(fileName: fileName),
                  FileManager.default.fileExists(atPath: url.path) else { return nil }
            return url
        }
    }

    static var lexiconURL: URL? {
        Bundle.main.url(forResource: lexiconFileName, withExtension: nil, subdirectory: assetSubdirectory)
    }

    /// Đủ tài sản trong bundle (giọng có sẵn `nu-10` + VLEX — giọng tải thêm / tự nhập cũng cần VLEX). Chỉ kiểm file, không
    /// đụng hàng đợi ⇒ gọi được từ main. Bundle không đổi lúc chạy nên tính một lần.
    static let isAvailable: Bool = {
        guard lexiconURL != nil else { return false }
        return VttsVoice.bundled.allSatisfy { modelURL(for: $0) != nil }
    }()

    // MARK: - API

    /// Nạp handle của giọng nếu chưa có. Trả ms nạp; `nil` khi đã nạp sẵn.
    @discardableResult
    func prepare(voice: VttsVoice) async throws -> Double? {
        try await onQueue { try self.loadHandle(voice).loadMs }
    }

    /// Tổng hợp một đoạn. Task bị huỷ ⇒ C dừng trước chunk front-end kế tiếp và hàm ném `CancellationError`. Chỉ nhận chữ
    /// đã qua `OfflineTTSTextPipeline` (profile `.vtts`) — kiểu `Prepared` chỉ pipeline tạo được.
    ///
    /// Câu toàn chữ ASCII mang cách đọc app vừa chèn (phiên âm tiếng Nhật, từ điển) đọc ở chế độ "vi" của runtime
    /// (`VttsLanguageRuns`); không có câu nào như vậy ⇒ một lượt `auto` như trước.
    func synthesize(text prepared: OfflineTTSTextPipeline.Prepared, voice: VttsVoice, lengthScale: Float) async throws -> Output {
        let runs = VttsLanguageRuns.split(
            prepared.text, japaneseReadings: prepared.japaneseReadings, dictionaryReadings: prepared.dictionaryReadings
        )
        let cancel = CancelToken()
        return try await withTaskCancellationHandler {
            try await onQueue {
                try self.runSynthesis(runs: runs, voice: voice, lengthScale: lengthScale, cancel: cancel)
            }
        } onCancel: {
            cancel.request()
        }
    }

    /// Nhả mọi handle. Không chặn (gọi được từ main): việc nhả xếp sau lượt đang chạy trên hàng đợi.
    func releaseAll() {
        queue.async { [self] in
            guard !handles.isEmpty else { return }
            let names = handles.keys.sorted().joined(separator: ", ")
            for handle in handles.values {
                vtts_bridge_destroy(handle)
            }
            handles.removeAll()
            AppLogger.shared.log("🗣️ [Vtts] Đã nhả runtime (\(names))")
        }
    }

    /// Nhả handle của **một** giọng (giọng tải thêm / tự nhập vừa bị xoá / thay file). Không chặn; giọng chưa nạp ⇒ không
    /// làm gì.
    func release(voiceId: String) {
        queue.async { [self] in
            guard let handle = handles.removeValue(forKey: voiceId) else { return }
            vtts_bridge_destroy(handle)
            AppLogger.shared.log("🗣️ [Vtts] Đã nhả giọng \(voiceId)")
        }
    }

    /// Nạp thử một file model lạ (nhập giọng `VttsImportedVoiceRepository`, tải giọng `VttsVoiceDownloadRepository`): handle
    /// **riêng** trên hàng đợi, đọc thử một
    /// câu ngắn rồi nhả ngay — không vào `handles`. File hỏng / khác phiên bản runtime ⇒ ném lỗi nạp / tổng hợp.
    func validateModel(at url: URL) async throws -> ModelCheck {
        guard let lexiconURL = Self.lexiconURL else { throw Failure.missingAssets }
        let bytes = Int64((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
        return try await onQueue {
            var code: Int32 = 0
            guard let handle = vtts_bridge_create(url.path, lexiconURL.path, &code) else {
                throw Failure.loadFailed(voice: url.lastPathComponent, code: code, name: Self.errorName(code))
            }
            defer { vtts_bridge_destroy(handle) }
            var pcm: UnsafeMutablePointer<Float>?
            var count = 0
            let synthesis = "Xin chào.".withCString { cText in
                vtts_bridge_synthesize(handle, cText, 1, &pcm, &count)
            }
            defer { vtts_bridge_free_pcm(pcm) }
            guard synthesis == VTTS_BRIDGE_OK, count > 0 else {
                throw Failure.synthesisFailed(
                    code: synthesis, name: Self.errorName(synthesis), vttsError: vtts_bridge_last_vtts_error(handle)
                )
            }
            return ModelCheck(
                sampleRate: Int(vtts_bridge_sample_rate(handle)),
                tokenSet: String(cString: vtts_bridge_token_set_name(handle)),
                bytes: bytes
            )
        }
    }

    // MARK: - Trên hàng đợi

    private func onQueue<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                continuation.resume(with: Result(catching: work))
            }
        }
    }

    private func loadHandle(_ voice: VttsVoice) throws -> (handle: OpaquePointer, loadMs: Double?) {
        if let existing = handles[voice.id] { return (existing, nil) }
        if !voice.isBundled, Self.modelURL(for: voice) == nil {
            AppLogger.shared.log("❌ [Vtts] Không thấy file giọng \(voice.id) (\(voice.fileName))")
            throw Failure.voiceFileMissing(voice: voice.displayName)
        }
        guard let modelURL = Self.modelURL(for: voice), let lexiconURL = Self.lexiconURL else {
            AppLogger.shared.log("❌ [Vtts] Thiếu tài sản trong bundle (\(Self.assetSubdirectory)/\(voice.fileName) hoặc \(Self.lexiconFileName))")
            throw Failure.missingAssets
        }
        let started = ProcessInfo.processInfo.systemUptime
        var code: Int32 = 0
        guard let handle = vtts_bridge_create(modelURL.path, lexiconURL.path, &code) else {
            let name = Self.errorName(code)
            AppLogger.shared.log("❌ [Vtts] Nạp giọng \(voice.id) lỗi \(code) \(name) (\(voice.fileName))")
            throw Failure.loadFailed(voice: voice.displayName, code: code, name: name)
        }
        handles[voice.id] = handle
        let loadMs = (ProcessInfo.processInfo.systemUptime - started) * 1_000
        let tokenSet = String(cString: vtts_bridge_token_set_name(handle))
        AppLogger.shared.log(
            "🗣️ [Vtts] Nạp giọng \(voice.id): bộ token \(tokenSet), \(vtts_bridge_sample_rate(handle)) Hz, "
                + String(format: "%.0f ms", loadMs) + " — \(ProcessMemoryProbe.snapshot().summary)"
        )
        return (handle, loadMs)
    }

    /// Các lượt (`VttsLanguageRuns`) chạy liền nhau trên hàng đợi, nối PCM với đúng khoảng lặng shim chèn giữa hai chunk
    /// (`vtts_bridge_chunk_gap_samples`) ⇒ nhịp như một lượt. Một lượt `auto` = đúng đường cũ.
    private func runSynthesis(
        runs: [VttsLanguageRuns.Run],
        voice: VttsVoice,
        lengthScale: Float,
        cancel: CancelToken
    ) throws -> Output {
        let handle = try loadHandle(voice).handle
        let started = ProcessInfo.processInfo.systemUptime
        let gap = Int(vtts_bridge_chunk_gap_samples(handle))
        var samples: [Float] = []
        var chunks = 0
        for run in runs {
            var pcm: UnsafeMutablePointer<Float>?
            var count = 0
            let mode = run.forceVietnamese ? VTTS_BRIDGE_MODE_VI : VTTS_BRIDGE_MODE_AUTO
            let code = run.text.withCString { cText in
                vtts_bridge_synthesize_mode(handle, cText, lengthScale, mode, cancel.pointer, &pcm, &count)
            }
            defer { vtts_bridge_free_pcm(pcm) }
            if code == VTTS_BRIDGE_ERR_CANCELLED { throw CancellationError() }
            guard code == VTTS_BRIDGE_OK else {
                let name = Self.errorName(code)
                let vttsError = vtts_bridge_last_vtts_error(handle)
                AppLogger.shared.log(
                    "❌ [Vtts] Tổng hợp lỗi \(code) \(name) (mã vtts \(vttsError)), giọng \(voice.id), \(run.text.count) ký tự"
                        + (run.forceVietnamese ? ", chế độ vi" : "")
                )
                throw Failure.synthesisFailed(code: code, name: name, vttsError: vttsError)
            }
            chunks += Int(vtts_bridge_last_chunk_count(handle))
            if let pcm, count > 0 {
                if !samples.isEmpty, gap > 0 { samples.append(contentsOf: repeatElement(Float(0), count: gap)) }
                samples.append(contentsOf: UnsafeBufferPointer(start: pcm, count: count))
            }
        }
        return Output(
            samples: samples,
            sampleRate: Int(vtts_bridge_sample_rate(handle)),
            chunkCount: chunks,
            runMs: (ProcessInfo.processInfo.systemUptime - started) * 1_000,
            forcedVietnameseRuns: runs.filter(\.forceVietnamese).count
        )
    }

    private static func errorName(_ code: Int32) -> String {
        String(cString: vtts_bridge_error_name(code))
    }

    /// Thẻ huỷ C của **một** lượt. `request()` gọi được từ luồng bất kỳ (ghi nguyên tử bên C); C đọc thẻ trước mỗi chunk.
    private final class CancelToken: @unchecked Sendable {
        let pointer: OpaquePointer?

        init() {
            pointer = vtts_bridge_cancel_create()
        }

        func request() {
            vtts_bridge_cancel_request(pointer)
        }

        deinit {
            vtts_bridge_cancel_destroy(pointer)
        }
    }
}

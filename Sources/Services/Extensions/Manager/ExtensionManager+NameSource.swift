import Foundation
import JavaScriptCore

/// Script `name` của tiện ích loại `name` (loại riêng của Tàng Công Các, plan `2026-12-10-plan-name-extension.md`):
/// `execute(url)` ⇒ `Response.success({ title, packs: [{ title, source, content, error?, link? }] })`, hoặc `data` là
/// mảng pack trần. Tìm truyện dùng `search.js` thường (`searchPage`). Mỗi lượt một `JSExecutor` mới; lỗi bọc
/// `ExtensionLoadError` để màn gọi dựng "Mở link lỗi" (`extensions-js.md`).
///
/// Quy tắc parse (khoan dung như các script danh sách):
/// - Pack thiếu `content` mà không có `error` ⇒ bỏ. `content` là mảng chuỗi ⇒ nối bằng xuống dòng.
/// - `source` dự phòng `host`; `title` dự phòng `name`.
///
/// **Đo thời gian** (anh Bửu: "lấy name bằng ext bị chậm rất bất thường"): executor gắn `JSFetchTimingRecorder` ⇒ log
/// `⏱️ [NameSource]` cho độ trễ từ lúc bấm tới lúc script bắt đầu (`requestedAt` — pool concurrency bận), dựng executor,
/// đồng bộ cookie, từng `fetch`, rồi một dòng tổng: nạp script / chạy (fetch vs phần còn lại = dựng HTML + chạy JS) /
/// đọc kết quả. Chỉ ghi khi đã bật "Ghi log hệ thống".
extension ExtensionManager {
    func namePacks(
        localPath: String,
        downloadUrl: String = "",
        url: String,
        configJson: String = "{}",
        requestedAt: CFAbsoluteTime? = nil
    ) async throws -> NameSourcePack.Batch {
        let timing = JSFetchTimingRecorder(tag: "NameSource")
        let startedAt = CFAbsoluteTimeGetCurrent()
        if let requestedAt {
            timing.log(String(format: "Bắt đầu chạy name.js sau %.0f ms kể từ lúc bấm", (startedAt - requestedAt) * 1000))
        }
        var executor: JSExecutor?
        do {
            let script = try entryScript(localPath: localPath, scriptKey: "name")
            AppLogger.shared.log("🔍 [ExtensionManager][\(script.fileName)]: arguments=[\(url)]")
            let scriptContent = try script.text()

            let runner = JSExecutor(localPath: localPath, downloadUrl: downloadUrl)
            executor = runner
            runner.fetchTiming = timing
            runner.injectGlobals(getCombinedConfigs(localPath: localPath, configJson: configJson))
            let setupMs = JSFetchTimingRecorder.ms(since: startedAt)

            // = `runAsync`, tách hai bước để đo riêng.
            let prepareStartedAt = CFAbsoluteTimeGetCurrent()
            try runner.prepareScript(scriptContent)
            let prepareMs = JSFetchTimingRecorder.ms(since: prepareStartedAt)
            let callStartedAt = CFAbsoluteTimeGetCurrent()
            let jsValue = try await runner.callAsync(functionName: "execute", arguments: [url])
            let callMs = JSFetchTimingRecorder.ms(since: callStartedAt)

            let readStartedAt = CFAbsoluteTimeGetCurrent()
            let cleanVal = try verifyJSResponse(jsValue, extName: ExtensionPackageReader.packageName(localPath: localPath), scriptName: "name")
            // JSValue gắn với JSContext của executor: ánh xạ xong trong lúc executor còn sống.
            let batch = withExtendedLifetime(runner) { Self.namePackBatch(from: cleanVal) }
            let readMs = JSFetchTimingRecorder.ms(since: readStartedAt)
            let lineCount = batch.packs.reduce(0) { $0 + $1.content.split(whereSeparator: \.isNewline).count }
            let fetches = timing.summary
            timing.log(String(
                format: "name.js xong %.0f ms: dựng executor %.0f · nạp script %.0f · chạy %.0f (cookie %.0f · fetch %d lần %.0f ms %.0f KB%@ · còn lại %.0f = dựng HTML + chạy JS) · đọc kết quả %.0f — %d bộ, ~%d dòng",
                JSFetchTimingRecorder.ms(since: startedAt), setupMs, prepareMs, callMs, fetches.cookieSyncMs,
                fetches.fetchCount, fetches.fetchMs, Double(fetches.fetchBytes) / 1024,
                fetches.browserCount > 0 ? ", \(fetches.browserCount) lần qua browser ẩn" : "",
                max(0, callMs - fetches.cookieSyncMs - fetches.fetchMs), readMs, batch.packs.count, lineCount
            ))
            updateDiagnostics(action: "name", input: "url: \(url)", status: "Success",
                              details: "Parsed \(batch.packs.count) packs, ~\(lineCount) lines")
            return batch
        } catch {
            if !(error is CancellationError) {
                let elapsed = JSFetchTimingRecorder.ms(since: startedAt)
                AppLogger.shared.log("❌ [NameSource] name.js lỗi sau \(Int(elapsed)) ms: \(error.localizedDescription)")
            }
            updateDiagnostics(action: "name", input: "url: \(url)", status: "Error", details: error.localizedDescription)
            throw ExtensionLoadError.wrapping(error, executor: executor)
        }
    }

    /// `data` của `Response.success` ⇒ `Batch`. Object ⇒ `title` + `packs` (dự phòng `data`); mảng ⇒ các pack, tên rỗng.
    internal static func namePackBatch(from value: JSValue) -> NameSourcePack.Batch {
        let rawPacks: [JSValue]
        var title = ""
        if value.isArray {
            rawPacks = JSValueReader.array(value)
        } else if JSValueReader.isPlainObject(value) {
            title = nameSourceText(value.forProperty("title")) ?? nameSourceText(value.forProperty("name")) ?? ""
            let list = value.forProperty("packs")
            rawPacks = JSValueReader.isPresent(list) ? JSValueReader.array(list) : JSValueReader.array(value.forProperty("data"))
        } else {
            rawPacks = []
        }
        var packs: [NameSourcePack] = []
        for raw in rawPacks where JSValueReader.isPlainObject(raw) {
            let contentValue = raw.forProperty("content")
            let content: String
            if let contentValue, contentValue.isArray {
                content = JSValueReader.stringArray(contentValue).joined(separator: "\n")
            } else {
                content = JSValueReader.cleanString(contentValue) ?? ""
            }
            let error = nameSourceText(raw.forProperty("error"))
            guard !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || error != nil else { continue }
            packs.append(NameSourcePack(
                id: "pack-\(packs.count)",
                title: nameSourceText(raw.forProperty("title")) ?? nameSourceText(raw.forProperty("name")) ?? "",
                source: nameSourceText(raw.forProperty("source")) ?? nameSourceText(raw.forProperty("host")) ?? "",
                content: content,
                error: error,
                link: nameSourceText(raw.forProperty("link"))
            ))
        }
        return NameSourcePack.Batch(title: title, packs: packs)
    }

    /// Chuỗi đã trim, rỗng / `null` / `undefined` ⇒ `nil`.
    private static func nameSourceText(_ value: JSValue?) -> String? {
        guard let text = JSValueReader.cleanString(value)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else { return nil }
        return text
    }
}

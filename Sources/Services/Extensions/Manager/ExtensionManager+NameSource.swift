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
extension ExtensionManager {
    func namePacks(localPath: String, downloadUrl: String = "", url: String, configJson: String = "{}") async throws -> NameSourcePack.Batch {
        var executor: JSExecutor?
        do {
            let script = try entryScript(localPath: localPath, scriptKey: "name")
            AppLogger.shared.log("🔍 [ExtensionManager][\(script.fileName)]: arguments=[\(url)]")
            let scriptContent = try script.text()

            let runner = JSExecutor(localPath: localPath, downloadUrl: downloadUrl)
            executor = runner
            runner.injectGlobals(getCombinedConfigs(localPath: localPath, configJson: configJson))

            let jsValue = try await runner.runAsync(scriptContent: scriptContent, functionName: "execute", arguments: [url])
            let cleanVal = try verifyJSResponse(jsValue, extName: ExtensionPackageReader.packageName(localPath: localPath), scriptName: "name")
            // JSValue gắn với JSContext của executor: ánh xạ xong trong lúc executor còn sống.
            let batch = withExtendedLifetime(runner) { Self.namePackBatch(from: cleanVal) }
            let lineCount = batch.packs.reduce(0) { $0 + $1.content.split(whereSeparator: \.isNewline).count }
            updateDiagnostics(action: "name", input: "url: \(url)", status: "Success",
                              details: "Parsed \(batch.packs.count) packs, ~\(lineCount) lines")
            return batch
        } catch {
            if !(error is CancellationError) {
                AppLogger.shared.log("❌ [NameSource] name.js lỗi: \(error.localizedDescription)")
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

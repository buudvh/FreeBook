import Foundation
import JavaScriptCore

/// Script `explore`: trang Khám phá dạng section theo hợp đồng extension (extension-api.md). Hợp đồng nói khai cả
/// `explore` lẫn `home` thì `explore` thắng, nhưng Tàng Công Các **cố ý giữ cả hai** (1.3.554): tab section đứng đầu, các
/// tab `home` và `genre` vẫn hiện (`DiscoveryView.fetchCatalog`).
///
/// Quy tắc parse:
/// - Section: `type` không phân biệt hoa thường; rỗng/lạ ⇒ bỏ cả section. `id` rỗng ⇒ `<type>_<vị trí>` (vị trí
///   trong mảng gốc); `id` trùng ⇒ thêm hậu tố. `shape` thiếu/lạ ⇒ `book`. Section không còn item nào ⇒ bỏ.
/// - Item: đọc qua `listItem` (an toàn với `undefined`/`null`, bìa resolve host item → `source`); tên rỗng ⇒ bỏ,
///   trừ item của section `banner` chỉ có ảnh (có `cover` và có `link` hoặc `action`).
///   **Không** lọc trùng — hợp đồng để việc đó cho script.
/// - Action (`more`, `action`): thiếu `type` ⇒ bỏ action; `type` lạ ⇒ `.unsupported`. `input` giữ nguyên văn
///   (với `detail` là URL item — khoá nhận diện sách).
extension ExtensionManager {
    func explore(localPath: String, downloadUrl: String = "", configJson: String = "{}") async throws -> [ExploreSection] {
        // Khai ngoài `do` để `catch` đọc được dấu vết fetch (`ExtensionLoadError.wrapping`).
        var executor: JSExecutor?
        do {
            let script = try entryScript(localPath: localPath, scriptKey: "explore")
            let scriptName = script.fileName
            AppLogger.shared.log("🔍 [ExtensionManager][\(scriptName)]: arguments=[], configJson=\(configJson)")
            let scriptContent = try script.text()

            let runner = JSExecutor(localPath: localPath, downloadUrl: downloadUrl)
            executor = runner
            let configs = getCombinedConfigs(localPath: localPath, configJson: configJson)
            runner.injectGlobals(configs)

            let jsValue = try await runner.runAsync(scriptContent: scriptContent, functionName: "execute", arguments: [])
            let cleanVal = try verifyJSResponse(jsValue, extName: ExtensionPackageReader.packageName(localPath: localPath), scriptName: "explore")
            let sourceHost = ExtensionHostResolver.sourceUrl(localPath: localPath)
            // JSValue gắn với JSContext của executor: ánh xạ xong trong lúc executor còn sống.
            let sections = withExtendedLifetime(runner) {
                Self.exploreSections(from: cleanVal, sourceHost: sourceHost)
            }
            let itemCount = sections.reduce(0) { $0 + $1.items.count }
            updateDiagnostics(action: "explore", input: "localPath: \(localPath)", status: "Success", details: "Parsed \(sections.count) sections, \(itemCount) items")
            return sections
        } catch {
            if !(error is CancellationError) {
                AppLogger.shared.log("❌ [ExtensionManager] explore lỗi: \(error.localizedDescription)")
            }
            updateDiagnostics(action: "explore", input: "localPath: \(localPath)", status: "Error", details: error.localizedDescription)
            throw ExtensionLoadError.wrapping(error, executor: executor)
        }
    }

    /// Trang khám phá của một **script bất kỳ** (tab / thể loại `type: "explore"`, action `explore`): `execute(input)` trả
    /// sections như `explore.js` (hợp đồng vbook).
    func exploreScript(localPath: String, downloadUrl: String = "", configJson: String = "{}", script scriptName: String,
                       input: String) async throws -> [ExploreSection] {
        let value = try await runExploreScript(localPath: localPath, downloadUrl: downloadUrl, configJson: configJson,
                                               scriptName: scriptName, arguments: [input], label: "explore page")
        let sourceHost = ExtensionHostResolver.sourceUrl(localPath: localPath)
        return withExtendedLifetime(value.runner) { Self.exploreSections(from: value.data, sourceHost: sourceHost) }
    }

    /// Một trang của section **tự nạp**: `script` `execute(input, page)` (`page` = `""` ở trang đầu, sau là `data2` lượt
    /// trước) trả item như item khám phá (`action`, `type`… áp như thường). `next` rỗng / trùng ⇒ `nil`.
    func exploreSectionPage(localPath: String, downloadUrl: String = "", configJson: String = "{}",
                            section: ExploreSection, page: String) async throws -> (items: [ExploreItem], next: String?) {
        let value = try await runExploreScript(localPath: localPath, downloadUrl: downloadUrl, configJson: configJson,
                                               scriptName: section.script, arguments: [section.input, page],
                                               label: "explore section")
        let sourceHost = ExtensionHostResolver.sourceUrl(localPath: localPath)
        let pageId = page.isEmpty ? section.id : "\(section.id)@\(page)"
        let items = withExtendedLifetime(value.runner) {
            Self.exploreItems(value.data, sectionId: pageId, allowsUnnamed: section.kind == .banner, sourceHost: sourceHost)
        }
        let next = value.next.flatMap { $0 == page ? nil : $0 }
        return (items, next)
    }

    /// Chạy `scriptName` (tên file trong gói) rồi trả `data` + token trang kế (`data2`). Lỗi bọc `ExtensionLoadError`.
    private func runExploreScript(localPath: String, downloadUrl: String, configJson: String, scriptName: String,
                                  arguments: [Any], label: String) async throws -> (data: JSValue, next: String?, runner: JSExecutor) {
        var executor: JSExecutor?
        do {
            guard let script = ExtensionPackageReader.script(named: scriptName, localPath: localPath) else {
                throw ExtensionManagerError.sourceResponse(message: "Không thấy script \(scriptName) trong tiện ích")
            }
            AppLogger.shared.log("🔍 [ExtensionManager][\(script.fileName)] \(label): arguments=\(arguments)")
            let runner = JSExecutor(localPath: localPath, downloadUrl: downloadUrl)
            executor = runner
            runner.injectGlobals(getCombinedConfigs(localPath: localPath, configJson: configJson))
            let raw = try await runner.runAsync(scriptContent: try script.text(), functionName: "execute", arguments: arguments)
            let own = raw.isObject ? JSValueReader.cleanString(raw.objectForKeyedSubscript("next")) : nil
            let next = own.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
            let data = try verifyJSResponse(raw, extName: ExtensionPackageReader.packageName(localPath: localPath), scriptName: label)
            return (data, next, runner)
        } catch {
            if !(error is CancellationError) {
                AppLogger.shared.log("❌ [ExtensionManager] \(label) \(scriptName) lỗi: \(error.localizedDescription)")
            }
            throw ExtensionLoadError.wrapping(error, executor: executor)
        }
    }

    // MARK: - Parse

    /// Mảng section gốc → `[ExploreSection]`. Giá trị không phải mảng ⇒ `[]`.
    internal static func exploreSections(from value: JSValue, sourceHost: String?) -> [ExploreSection] {
        var sections: [ExploreSection] = []
        var usedIds = Set<String>()
        for (index, raw) in exploreElements(value).enumerated() where JSValueReader.isPlainObject(raw) {
            let rawType = exploreToken(raw.forProperty("type"))
            guard let kind = exploreSectionKind(rawType) else {
                if !rawType.isEmpty {
                    AppLogger.shared.log("⚠️ [ExtensionManager] explore: bỏ section kiểu lạ '\(rawType)'")
                }
                continue
            }
            let baseId = ExtensionHostResolver.nonEmpty(JSValueReader.cleanString(raw.forProperty("id"))) ?? "\(rawType)_\(index)"
            var id = baseId
            var suffix = 2
            while usedIds.contains(id) {
                id = "\(baseId)_\(suffix)"
                suffix += 1
            }
            usedIds.insert(id)

            let items = exploreItems(raw.forProperty("items"), sectionId: id, allowsUnnamed: kind == .banner, sourceHost: sourceHost)
            // Section tự nạp (hợp đồng vbook): `script` (+ `input`) thay cho `items` — giữ lại dù chưa có item nào.
            let script = items.isEmpty ? exploreText(raw.forProperty("script")) : ""
            guard !items.isEmpty || !script.isEmpty else { continue }
            var section = ExploreSection(
                id: id,
                title: exploreText(raw.forProperty("title")),
                subtitle: exploreText(raw.forProperty("subtitle")),
                kind: kind,
                shape: ExploreSection.Shape(rawValue: exploreToken(raw.forProperty("shape"))) ?? .book,
                items: items,
                more: exploreAction(raw.forProperty("more"))
            )
            section.script = script
            section.input = JSValueReader.cleanString(raw.forProperty("input")) ?? ""
            sections.append(section)
        }
        return sections
    }

    /// Các item của một section; phần tử không phải object hoặc tên rỗng ⇒ bỏ. `allowsUnnamed` (banner): giữ item
    /// không tên nếu còn ảnh để hiện và chỗ để mở (`link` hoặc `action`) — banner thường chỉ là ảnh quảng bá.
    private static func exploreItems(_ value: JSValue?, sectionId: String, allowsUnnamed: Bool, sourceHost: String?) -> [ExploreItem] {
        var items: [ExploreItem] = []
        for raw in exploreElements(value) where JSValueReader.isPlainObject(raw) {
            var dict: [String: JSValue] = [:]
            for key in JSValueReader.keys(raw) {
                dict[key] = raw.forProperty(key)
            }
            let base = listItem(from: dict, sourceHost: sourceHost)
            let name = base.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let action = exploreAction(dict["action"])
            let isImageOnly = allowsUnnamed && !base.cover.isEmpty
                && (ExtensionHostResolver.nonEmpty(base.link) != nil || action != nil)
            guard !name.isEmpty || isImageOnly else { continue }
            items.append(ExploreItem(
                id: "\(sectionId)#\(items.count)",
                name: name,
                cover: base.cover,
                link: base.link,
                description: base.description.trimmingCharacters(in: .whitespacesAndNewlines),
                tag: base.tag,
                host: base.host,
                type: base.type.lowercased(),
                action: action,
                author: base.author,
                avatar: base.avatar,
                forumInfo: base.forumInfo
            ))
        }
        return items
    }

    /// `more` của section / `action` của item. Không phải object hoặc thiếu `type` ⇒ `nil`.
    private static func exploreAction(_ value: JSValue?) -> ExploreAction? {
        guard let value, JSValueReader.isPlainObject(value) else { return nil }
        let rawType = exploreToken(value.forProperty("type"))
        guard !rawType.isEmpty else { return nil }
        return ExploreAction(
            kind: ExploreAction.Kind(rawValue: rawType) ?? .unsupported,
            rawType: rawType,
            name: exploreText(value.forProperty("name")),
            script: exploreText(value.forProperty("script")),
            input: JSValueReader.cleanString(value.forProperty("input")) ?? ""
        )
    }

    /// Phần tử của mảng JS. Nhận cả đối tượng giống mảng (có `length` là số) — cùng độ khoan dung với
    /// `toDictionaryArray` của các script danh sách; giá trị khác ⇒ `[]`.
    private static func exploreElements(_ value: JSValue?) -> [JSValue] {
        guard let value, JSValueReader.isPresent(value), value.isObject else { return [] }
        if value.isArray { return JSValueReader.array(value) }
        guard let lengthValue = value.forProperty("length"), lengthValue.isNumber else { return [] }
        let length = Int(lengthValue.toInt32())
        guard length > 0 else { return [] }
        return (0..<length).compactMap { index -> JSValue? in value.atIndex(index) }
    }

    /// `type` section → kiểu bố cục. Nhận thêm vài biến thể chính tả gặp ở script thực tế của `horizontal_list`.
    private static func exploreSectionKind(_ token: String) -> ExploreSection.Kind? {
        let key = token.replacingOccurrences(of: "-", with: "_")
        if let kind = ExploreSection.Kind(rawValue: key) { return kind }
        return ["horizontallist", "horizental_list"].contains(key) ? .horizontalList : nil
    }

    /// Chuỗi đã trim + chữ thường (`type`, `shape`); thiếu ⇒ `""`.
    private static func exploreToken(_ value: JSValue?) -> String {
        exploreText(value).lowercased()
    }

    /// Chuỗi hiển thị đã trim; thiếu/`undefined`/`null` ⇒ `""`.
    private static func exploreText(_ value: JSValue?) -> String {
        (JSValueReader.cleanString(value) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

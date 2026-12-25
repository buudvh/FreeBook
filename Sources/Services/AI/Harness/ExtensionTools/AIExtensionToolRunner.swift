import Foundation

/// Chạy một công cụ của tiện ích loại `tool`: `execute(input, context)` trong một `JSExecutor` mới, đã khoá theo quyền
/// người đọc bật (`JSExecutor+ToolSandbox`) và có hạn chờ.
enum AIExtensionToolRunner {
    /// `arguments` đã qua `AIExtensionToolArguments.resolve`. `position == nil` (Chạy thử) ⇒ `context` rỗng.
    static func run(
        _ tool: AIExtensionTool, arguments: AIJSONValue, position: AIExtensionToolContext.Position?
    ) async throws -> AIExtensionToolReply {
        guard let ext = ExtensionLibraryRepository.snapshot(packageId: tool.packageId),
              let manifest = AIExtensionToolManifest.load(ext) else {
            throw AISourceError("Tiện ích \(tool.extensionName) không còn trong máy.")
        }
        let granted = AIExtensionToolStore.shared.preferences(packageId: ext.packageId).granted(in: manifest)
        let snapshot = ExtensionExecutionSnapshot(ext)
        let startedAt = Date()
        do {
            let reply = try await AIExtensionToolDeadline.run(seconds: tool.timeout) {
                try await execute(tool, in: snapshot, arguments: arguments, granted: granted, position: position)
            }
            guard !reply.isEmpty else { throw AISourceError("Công cụ không trả về gì.") }
            AppLogger.shared.log("🧰 [AITool] \(tool.extensionName) / \(tool.name) xong sau \(elapsed(startedAt)) giây")
            return reply
        } catch {
            if !(error is CancellationError) {
                AppLogger.shared.log("❌ [AITool] \(tool.extensionName) / \(tool.name): \(error.localizedDescription)")
            }
            throw error
        }
    }

    private static func execute(
        _ tool: AIExtensionTool,
        in ext: ExtensionExecutionSnapshot,
        arguments: AIJSONValue,
        granted: Set<AIExtensionToolNeed>,
        position: AIExtensionToolContext.Position?
    ) async throws -> AIExtensionToolReply {
        guard let script = ExtensionPackageReader.script(named: tool.script, localPath: ext.localPath) else {
            throw AISourceError("Tiện ích thiếu file \(tool.script).")
        }
        let context = await AIExtensionToolContext.make(granted: granted, position: position)
        try Task.checkCancellation()
        let executor = JSExecutor(localPath: ext.localPath, downloadUrl: ext.downloadUrl)
        executor.restrictForTool(allowsNetwork: granted.contains(.network))
        executor.injectGlobals(ExtensionManager.shared.getCombinedConfigs(
            localPath: ext.localPath, configJson: ext.configJson
        ))
        let value = try await executor.runAsync(
            scriptContent: try script.text(), functionName: "execute", arguments: [arguments.foundationValue, context]
        )
        let data = try ExtensionManager.shared.verifyJSResponse(value, extName: ext.name, scriptName: "tool")
        return withExtendedLifetime(executor) { AIExtensionToolReplyMapper.reply(from: data) }
    }

    private static func elapsed(_ start: Date) -> String {
        String(format: "%.1f", Date().timeIntervalSince(start))
    }
}

import SwiftUI

/// **Chạy thử** một công cụ với quyền và cấu hình đang lưu, không qua AI. Không có truyện nào đang mở nên `context` rỗng.
struct ExtensionToolTrialSection: View {
    let tools: [AIExtensionTool]
    let flushPendingConfig: () -> Void

    @State private var selectedName = ""
    /// Khoá `<công cụ>.<ô>`.
    @State private var drafts: [String: String] = [:]
    @State private var result = ""
    @State private var isFailure = false
    @State private var runningTask: Task<Void, Never>?

    private var tool: AIExtensionTool? {
        tools.first { $0.name == selectedName } ?? tools.first
    }

    var body: some View {
        Section {
            if let tool {
                if tools.count > 1 {
                    Picker("Công cụ", selection: Binding(get: { tool.name }, set: { selectedName = $0 })) {
                        ForEach(tools) { Text($0.title).tag($0.name) }
                    }
                }
                ForEach(tool.inputs) { field($0, of: tool) }
                // Chiều cao cố định: chạy xong không đẩy nút đi chỗ khác.
                ScrollView {
                    Text(verbatim: result.isEmpty ? "Kết quả hiện ở đây." : result)
                        .font(.footnote)
                        .foregroundColor(isFailure ? .red : (result.isEmpty ? .secondary : .primary))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 160)
                Button(action: { toggle(tool) }) {
                    Label(runningTask == nil ? "Chạy thử" : "Đang chạy… (chạm để dừng)",
                          systemImage: runningTask == nil ? "play" : "stop")
                }
                .buttonStyle(.appFilled)
            }
        } header: {
            Text("Chạy thử")
        }
        .onDisappear { stop() }
    }

    @ViewBuilder
    private func field(_ input: AIExtensionToolInput, of tool: AIExtensionTool) -> some View {
        let text = Binding(
            get: { drafts["\(tool.name).\(input.key)"] ?? "" },
            set: { drafts["\(tool.name).\(input.key)"] = $0 }
        )
        let label = input.description.isEmpty ? input.key : input.description
        switch input.kind {
        case .boolean:
            Toggle(label, isOn: Binding(get: { text.wrappedValue == "true" }, set: { text.wrappedValue = $0 ? "true" : "false" }))
        case .choice:
            Picker(label, selection: text) {
                Text("Không chọn").tag("")
                ForEach(input.values, id: \.self) { Text(verbatim: $0).tag($0) }
            }
        case .result:
            TextField("Dán link trang web", text: text)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .string, .number, .list:
            TextField(label, text: text, axis: .vertical)
                .lineLimit(1...3)
        }
    }

    private func toggle(_ tool: AIExtensionTool) {
        guard runningTask == nil else {
            stop()
            return
        }
        flushPendingConfig()
        result = ""
        isFailure = false
        let arguments = self.arguments(of: tool)
        runningTask = Task { @MainActor in
            do {
                let resolved = try AIExtensionToolArguments.resolve(tool, arguments, session: nil)
                let reply = try await AIExtensionToolRunner.run(tool, arguments: resolved.values, position: nil)
                guard !Task.isCancelled else { return }
                result = Self.describe(reply)
            } catch {
                guard !(error is CancellationError), !Task.isCancelled else { return }
                isFailure = true
                result = error.localizedDescription
            }
            runningTask = nil
        }
    }

    private func stop() {
        runningTask?.cancel()
        runningTask = nil
    }

    private func arguments(of tool: AIExtensionTool) -> AIJSONValue {
        var values: [String: AIJSONValue] = [:]
        for input in tool.inputs {
            let text = (drafts["\(tool.name).\(input.key)"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }
            switch input.kind {
            case .number:
                values[input.key] = Double(text.replacingOccurrences(of: ",", with: ".")).map(AIJSONValue.double) ?? .string(text)
            case .boolean:
                values[input.key] = .bool(text == "true")
            case .list:
                values[input.key] = .array(text.components(separatedBy: ",").map {
                    .string($0.trimmingCharacters(in: .whitespaces))
                })
            case .string, .choice, .result:
                values[input.key] = .string(text)
            }
        }
        return .object(values)
    }

    private static func describe(_ reply: AIExtensionToolReply) -> String {
        var blocks: [String] = []
        if !reply.note.isEmpty { blocks.append(reply.note) }
        if let verification = reply.output.verification { blocks.append("\(verification.title): \(verification.url)") }
        if !reply.text.isEmpty { blocks.append(reply.text) }
        blocks += reply.output.links.map { "\($0.title)\n\($0.url)\n\($0.summary)" }
        if let table = reply.output.table {
            blocks.append(([table.columns] + table.rows).map { $0.joined(separator: " | ") }.joined(separator: "\n"))
        }
        if !reply.output.pictures.isEmpty { blocks.append("\(reply.output.pictures.count) ảnh") }
        blocks += reply.books.map { "\($0.title) | \($0.author)\n\($0.link)" }
        if !reply.proposals.isEmpty { blocks.append("\(reply.proposals.count) đề xuất") }
        return blocks.joined(separator: "\n\n")
    }
}

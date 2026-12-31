import Foundation

/// Đích tải **VietTiny** của `ModelDownloadCenter`: một zip duy nhất `viettiny-v0.6.1.zip`
/// (~7,0 MB, 24 giọng + rhythm + letters + lexicon), kiểm SHA-256 rồi giải nén
/// (`VietTinyModelClient`). Không xếp hàng sau lượt VieNeu (không ghi chung file nào);
/// huỷ được bằng `cancel(id:)` như đích ViPocket.
extension ModelDownloadCenter {
    @discardableResult
    func startVietTinyModel() -> Task<Void, Never>? {
        let id = Target.vietTinyModel
        if let running = tasks[id] { return running }
        let token = UUID()
        tokens[id] = token
        upsert(Entry(
            id: id,
            title: "Model VietTiny",
            message: "Bắt đầu tải…",
            fraction: 0
        ))

        let task = Task { [weak self] in
            guard let self, self.tokens[id] == token, !Task.isCancelled else { return }
            self.markVietTinyStarted(id: id)
            var failure: String?
            var cancelled = false
            do {
                try await Self.downloadVietTiny { completed, total in
                    Task { @MainActor in
                        ModelDownloadCenter.shared.applyVietTinyProgress(
                            id: id, token: token, completed: completed, total: total
                        )
                    }
                }
            } catch {
                if Task.isCancelled || error is CancellationError
                    || (error as? URLError)?.code == .cancelled {
                    cancelled = true
                } else {
                    failure = error.localizedDescription
                }
            }
            guard self.tokens[id] == token else { return }
            self.tokens[id] = nil
            if cancelled {
                self.tasks[id] = nil
                self.entries.removeAll { $0.id == id }
            } else {
                self.finish(id: id, title: "Model VietTiny", failure: failure)
                if failure == nil, TTSManager.shared.tool == VietTinyModelStore.tool {
                    TTSManager.shared.scheduleNghiWarmUp()
                }
            }
        }
        tasks[id] = task
        return task
    }

    private nonisolated static func downloadVietTiny(
        report: @escaping @Sendable (Int64, Int64) -> Void
    ) async throws {
        try await VietTinyModelClient.prefetch(report: report)
    }

    private func markVietTinyStarted(id: String) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].isQueued = false
        entries[index].message = "Đang tải model VietTiny…"
    }

    private func applyVietTinyProgress(
        id: String, token: UUID, completed: Int64, total: Int64
    ) {
        guard tokens[id] == token,
              let index = entries.firstIndex(where: { $0.id == id }),
              entries[index].state.isRunning else { return }
        entries[index].isQueued = false
        entries[index].message = "Đang tải model VietTiny…"
        entries[index].completedBytes = completed
        entries[index].totalBytes = total
        entries[index].fraction = total > 0
            ? min(1, max(0, Double(completed) / Double(total))) : nil
    }
}

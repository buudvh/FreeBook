import Foundation

/// Đích tải **ViPocket** của `ModelDownloadCenter`: model v2 fp16 + `sea_g2p.bin` dùng chung nếu thiếu.
///
/// Xếp hàng sau lượt VieNeu đang chạy (`vieNeuTail`) vì hai bên cùng ghi `sea_g2p.bin` vào một chỗ —
/// hai lượt cùng tải là cùng ghi `.partial`. Huỷ được bằng `cancel(id:)` như đích VieNeu.
extension ModelDownloadCenter {
    @discardableResult
    func startViPocketModel() -> Task<Void, Never>? {
        let id = Target.viPocketModel
        if let running = tasks[id] { return running }
        let token = UUID()
        tokens[id] = token
        let previous = vieNeuTail
        let isQueued = isVieNeuBusy
        var entry = Entry(
            id: id,
            title: "Model ViPocket",
            message: isQueued ? "Đang chờ lượt tải khác…" : "Bắt đầu tải…",
            fraction: 0
        )
        entry.isQueued = isQueued
        upsert(entry)

        let task = Task { [weak self] in
            await previous?.value
            guard let self, self.tokens[id] == token, !Task.isCancelled else { return }
            self.markViPocketStarted(id: id)
            var failure: String?
            var cancelled = false
            do {
                try await Self.downloadViPocket { completed, total in
                    Task { @MainActor in
                        ModelDownloadCenter.shared.applyViPocketProgress(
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
                self.finish(id: id, title: "Model ViPocket", failure: failure)
                if failure == nil, TTSManager.shared.tool == ViPocketModelStore.tool {
                    TTSManager.shared.scheduleNghiWarmUp()
                }
            }
        }
        tasks[id] = task
        vieNeuTail = task
        return task
    }

    private nonisolated static func downloadViPocket(
        report: @escaping @Sendable (Int64, Int64) -> Void
    ) async throws {
        try await ViPocketModelClient.prefetch(report: report)
    }

    private func markViPocketStarted(id: String) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].isQueued = false
        entries[index].message = "Đang tải model ViPocket…"
    }

    private func applyViPocketProgress(
        id: String, token: UUID, completed: Int64, total: Int64
    ) {
        guard tokens[id] == token,
              let index = entries.firstIndex(where: { $0.id == id }),
              entries[index].state.isRunning else { return }
        entries[index].isQueued = false
        entries[index].message = "Đang tải model ViPocket…"
        entries[index].completedBytes = completed
        entries[index].totalBytes = total
        entries[index].fraction = total > 0
            ? min(1, max(0, Double(completed) / Double(total))) : nil
    }
}

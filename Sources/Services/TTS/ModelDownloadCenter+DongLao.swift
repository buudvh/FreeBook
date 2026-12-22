import Foundation

/// Đích tải **DongLao** của `ModelDownloadCenter`: gói lõi (GGUF all-q8 + `sea_g2p.bin`
/// dùng chung nếu thiếu + giọng mặc định) và từng giọng preset tải lười.
///
/// Xếp hàng sau lượt VieNeu đang chạy (`vieNeuTail`) vì các bên cùng ghi `sea_g2p.bin`
/// vào một chỗ — hai lượt cùng tải là cùng ghi `.partial`. Huỷ được bằng `cancel(id:)`
/// như đích VieNeu / ViPocket (xem `isCancellable` ở `ModelDownloadCenter+VieNeu`).
extension ModelDownloadCenter {
    @discardableResult
    func startDongLaoModel(
        voiceID: String = DongLaoModelStore.defaultVoiceID
    ) -> Task<Void, Never>? {
        let resolved = DongLaoVoiceCatalog.resolvedVoiceID(voiceID)
        return startDongLaoJob(id: Target.dongLaoModel, title: "Model DongLao") { report in
            try await DongLaoModelClient.prefetch(voiceID: resolved, report: report)
        }
    }

    /// Một giọng preset (vài chục KB) — tải khi người dùng chọn / nghe thử giọng chưa có.
    @discardableResult
    func startDongLaoVoice(voiceID: String) -> Task<Void, Never>? {
        let resolved = DongLaoVoiceCatalog.resolvedVoiceID(voiceID)
        let name = DongLaoVoiceCatalog.voice(id: resolved)?.name ?? resolved
        return startDongLaoJob(
            id: Target.dongLaoVoice(resolved), title: "Giọng DongLao \(name)"
        ) { report in
            report(0, 0)
            try await DongLaoModelClient.downloadVoice(voiceID: resolved)
            report(1, 1)
        }
    }

    /// Gói encoder clone giọng (~312 MiB) — tải khi clone lần đầu, huỷ được như model.
    @discardableResult
    func startDongLaoEncoder() -> Task<Void, Never>? {
        startDongLaoJob(id: Target.dongLaoEncoder, title: "Encoder clone giọng DongLao") { report in
            try await DongLaoVoiceEncoder.downloadPack(report: report)
        }
    }

    // MARK: - Nội bộ

    private func startDongLaoJob(
        id: String,
        title: String,
        work: @escaping @Sendable (@escaping @Sendable (Int64, Int64) -> Void) async throws -> Void
    ) -> Task<Void, Never>? {
        if let running = tasks[id] { return running }
        let token = UUID()
        tokens[id] = token
        let previous = vieNeuTail
        let isQueued = isVieNeuBusy
        var entry = Entry(
            id: id,
            title: title,
            message: isQueued ? "Đang chờ lượt tải khác…" : "Bắt đầu tải…",
            fraction: 0
        )
        entry.isQueued = isQueued
        upsert(entry)

        let task = Task { [weak self] in
            await previous?.value
            guard let self, self.tokens[id] == token, !Task.isCancelled else { return }
            self.markDongLaoStarted(id: id, title: title)
            var failure: String?
            var cancelled = false
            do {
                try await work { completed, total in
                    Task { @MainActor in
                        ModelDownloadCenter.shared.applyDongLaoProgress(
                            id: id, token: token, title: title,
                            completed: completed, total: total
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
                self.finish(id: id, title: title, failure: failure)
                if failure == nil, TTSManager.shared.tool == DongLaoModelStore.tool {
                    TTSManager.shared.scheduleNghiWarmUp()
                }
                if failure == nil, id == Target.dongLaoModel {
                    // Model xong ⇒ chuẩn bị decoder Core ML ở nền (tải gói + biên dịch +
                    // tự kiểm); chưa có gói trên kho thì lỗi lặng, đọc ggml như thường.
                    DongLaoCoreMLRoute.shared.prepareIfNeeded(reason: "tải xong model DongLao")
                }
            }
        }
        tasks[id] = task
        vieNeuTail = task
        return task
    }

    private func markDongLaoStarted(id: String, title: String) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].isQueued = false
        entries[index].message = "Đang tải \(title)…"
    }

    private func applyDongLaoProgress(
        id: String, token: UUID, title: String, completed: Int64, total: Int64
    ) {
        guard tokens[id] == token,
              let index = entries.firstIndex(where: { $0.id == id }),
              entries[index].state.isRunning else { return }
        entries[index].isQueued = false
        entries[index].message = "Đang tải \(title)…"
        entries[index].completedBytes = completed
        entries[index].totalBytes = total
        entries[index].fraction = total > 0
            ? min(1, max(0, Double(completed) / Double(total))) : nil
    }
}

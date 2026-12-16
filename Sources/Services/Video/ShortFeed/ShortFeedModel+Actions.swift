import Foundation
import SwiftData

/// Thao tác người dùng của `ShortFeedModel`: chạm dừng / phát, tắt tiếng, thử lại, lưu lên Kệ, mở màn xem phim.
extension ShortFeedModel {
    /// Chạm một lần vào video: dừng ↔ phát (ý muốn của người dùng — giữ qua ra nền / bị che).
    func togglePlay() {
        guard !isClosed, let id = currentId, case .player = pageStates[id] else { return }
        isUserPaused.toggle()
        // Người dùng chủ động phát ⇒ bỏ chặn ngắt âm thanh còn treo (iOS không luôn gửi `.ended`).
        if !isUserPaused { blockers.remove(.interruption) }
        AppLogger.shared.log("⏯️ [ShortFeed] Người dùng \(isUserPaused ? "dừng" : "phát tiếp")")
        applyPlayback()
    }

    /// Tắt / bật tiếng cả feed (mọi trình phát). Bật tiếng lúc đang phát ⇒ giành phiên âm thanh (dừng TTS / nhạc).
    func toggleMute() {
        guard !isClosed else { return }
        isMuted.toggle()
        pool.setMuted(isMuted)
        if !isMuted, let id = currentId, shouldPlay(id) {
            audioSession.claim(muted: false)
        }
    }

    /// Nút "Thử lại" của trang lỗi: nạp lại từ đầu (mục lục → track → phân giải) ở chế độ trang hiện.
    func retry(_ id: String) {
        guard !isClosed else { return }
        AppLogger.shared.log("🔁 [ShortFeed] Thử lại video \"\(entry(id)?.name ?? id)\"")
        resetPage(id)
        if id == currentId {
            activateCurrent()
        }
    }

    // MARK: - Lưu

    /// Đọc lại "đã ở trên Kệ" của một trang (View gọi khi trang hiện — chỉ đọc).
    func refreshSaved(_ id: String, in context: ModelContext) {
        guard let entry = entry(id) else { return }
        let saved = source.isSaved(entry, in: context)
        if saved, !savedIds.contains(id) {
            savedIds.insert(id)
        } else if !saved, savedIds.contains(id) {
            savedIds.remove(id)
        }
    }

    /// Nút lưu / chạm đúp: đưa video lên Kệ (nguồn feed quyết cách lưu). Đã lưu / đang lưu ⇒ bỏ qua.
    func save(_ id: String, modelContainer: ModelContainer) {
        guard !isClosed, !savingIds.contains(id), !savedIds.contains(id), let entry = entry(id) else { return }
        savingIds.insert(id)
        let source = source
        Task { [weak self] in
            let outcome = await source.save(entry, modelContainer: modelContainer)
            guard let self else { return }
            self.savingIds.remove(id)
            switch outcome {
            case .added, .alreadyOnShelf:
                self.savedIds.insert(id)
            case .failed(let message):
                AppLogger.shared.log("❌ [ShortFeed] Lưu \"\(entry.name)\" lên kệ lỗi: \(message)")
            }
            self.saveNotice = SaveNotice(title: entry.name, outcome: outcome)
        }
    }

    // MARK: - Cho View

    func playerSlot(for id: String) -> ShortFeedPlayerSlot? {
        pool.slot(for: id)
    }

    /// Màn xem phim của trang (nút ⓘ) — View gọi `coverBegan()` trước khi mở.
    func watchRequest(for id: String) -> VideoWatchRequest? {
        entry(id).map { source.watchRequest(for: $0) }
    }

    func headerTitle(for id: String) -> String? {
        guard let entry = entry(id), let index = index(of: id) else { return nil }
        return source.headerTitle(for: entry, index: index, total: entries.count)
    }
}

import Foundation
import Observation

/// Lượt "Trước đó có gì?" của từng truyện trong phiên app. Đóng màn giữa chừng thì lượt vẫn chạy, mở lại thấy kết quả;
/// không ghi đĩa.
@MainActor
@Observable
final class BookRecapStore {
    static let shared = BookRecapStore()

    enum Phase: Equatable {
        case running
        case done(BookRecap)
        case failed(String)
    }

    private struct Entry {
        let chapterIndex: Int
        var phase: Phase
        let runId: UUID
    }

    private var entries: [String: Entry] = [:]
    @ObservationIgnored private var tasks: [String: Task<Void, Never>] = [:]

    private init() {}

    /// `nil` ⇒ chưa có lượt nào cho đúng chỗ đang đọc này.
    func phase(bookId: String, chapterIndex: Int) -> Phase? {
        guard let entry = entries[bookId], entry.chapterIndex == chapterIndex else { return nil }
        return entry.phase
    }

    /// Có kết quả hoặc đang chạy cho đúng chỗ này thì giữ, không thì gọi AI.
    func startIfNeeded(_ request: BookRecapRequest) {
        switch phase(bookId: request.bookId, chapterIndex: request.chapterIndex) {
        case .running, .done: return
        case .failed, nil: start(request)
        }
    }

    func start(_ request: BookRecapRequest) {
        tasks[request.bookId]?.cancel()
        let runId = UUID()
        let config = AISettingsStore.shared.loadConfiguration()
        guard !config.selectedModel.isEmpty else {
            entries[request.bookId] = Entry(
                chapterIndex: request.chapterIndex,
                phase: .failed("Chưa chọn model AI. Vào Cài đặt AI để load model rồi thử lại."), runId: runId
            )
            return
        }
        entries[request.bookId] = Entry(chapterIndex: request.chapterIndex, phase: .running, runId: runId)
        tasks[request.bookId] = Task {
            let phase: Phase
            do {
                phase = .done(try await Self.ask(request, config: config))
            } catch {
                guard !Task.isCancelled else { return }
                AppLogger.shared.log("❌ 🤖 [AIRecap] \(config.activeProfile.name) lỗi: \(error.localizedDescription)")
                phase = .failed(error.localizedDescription)
            }
            guard entries[request.bookId]?.runId == runId else { return }
            entries[request.bookId]?.phase = phase
        }
    }

    private static func ask(_ request: BookRecapRequest, config: AIConfiguration) async throws -> BookRecap {
        let prompt = try await BookRecapPromptBuilder.make(
            bookId: request.bookId, packageId: request.packageId,
            beforeChapter: request.chapterIndex, profile: config.activeProfile
        )
        AppLogger.shared.log("🤖 [AIRecap] Hỏi \(config.activeProfile.name) với \(prompt.chapterCount) chương trước chương \(request.chapterIndex + 1)")
        // Phiên riêng, không lưu: lượt này không lẫn vào lịch sử chat của truyện.
        let session = AIChatSession(bookId: request.bookId, title: "Trước đó có gì?", model: config.selectedModel)
        var reply = ""
        let stream = await AIRuntimeCoordinator.shared.makeChatStream(
            config: config, messages: prompt.messages, session: session, toolbox: nil
        )
        for try await event in stream {
            if case .text(let delta) = event { reply += delta }
        }
        try Task.checkCancellation()
        guard !reply.allSatisfy(\.isWhitespace) else { throw AIEmptyResponseError(providerName: config.activeProfile.name) }
        return BookRecap(reply: reply, beforeChapter: request.chapterIndex, chapterCount: prompt.chapterCount)
    }
}

import SwiftUI

/// **Cụm nút dịch** ở hàng aa…AA của thẻ ô nghĩa — panel Dịch (Reader + truyện tranh) và mọi màn Sửa từ / Thêm từ có ô
/// nghĩa (anh Bửu duyệt mockup https://claude.ai/artifact/24mDqWGaNdV3azNwJ2DYFX, 2026-12-05: "thêm các nút dịch chứa
/// icon của ext dịch khác nếu có … mỗi hàng ext có 2 nút convert sang tiếng anh và tiếng việt", "Nhấn vào nút sẽ dịch và
/// hiển thị ngay trên ô nhập nghĩa", "thêm nút … đầu nữa để dịch chúng về vp (tất cả màn đều có)", "nút QT hợp hơn"; chọn
/// kiểu B cho Nhật · Anh và "Cho tất cả (kể cả màn dịch) đều có đoán nhật anh luôn").
///
/// Thứ tự: vạch ngăn, [QT] (icon app, badge QT), cụm [Nhật][Anh] (icon riêng 名 viền vàng, badge vàng), rồi mỗi tiện ích
/// dịch đã cài một cặp [EN][VI] (icon tiện ích, xếp theo tên). Nút trong một cụm đứng sát nhau, giữa các cụm hở 2 pt; cả dải
/// cuộn ngang, ⚙ của chỗ gọi luôn đứng sau dải. Mọi chỗ dùng đều có đủ các cụm.
///
/// - QT = `TranslateUtils.translateTerm` của đúng phần đang chọn — cùng cách ra nghĩa gợi ý tự điền, để quay về QT sau
///   khi đã thử tiện ích / phiên âm / gõ tay.
/// - Nhật / Anh = `DictEntryEditPhoneticButtons.transliterate` (cần chữ Hán).
/// - **Chỉ dịch phần lõi** (Nhật / Anh từ 1.3.1187; QT + EN / VI từ 1.3.1245, anh Bửu: "Nút dịch của phần lọc name hãy chỉ
///   dịch lõi rồi ghép lại"): màn Sửa từ của màn duyệt Lọc name local đặt môi trường `dictEntryPhoneticAffixes` (chỉ khi
///   name bật công tắc Tiền tố / Hậu tố, chỉ mục cùng nhóm) ⇒ **mọi nút** bóc tiền tố / hậu tố (`LocalNameFilterPhonetic.split`),
///   dịch / phiên lõi rồi gắn lại nghĩa mục theo vị trí: 班森长老 + EN ⇒ "Benson trưởng lão", + QT ⇒ "Ban Sâm trưởng lão".
///   Không bóc được mục nào, hoặc nơi khác (panel Dịch, Sửa từ VP / Name, danh sách Hậu tố, Họ…) ⇒ dịch **cả phần đang chọn**.
/// - EN / VI = `translate.js` của tiện ích, dịch từ tiếng Trung (mã ở `MeaningTranslateEngineSupport`), model / kiểu dịch
///   theo cấu hình của tiện ích. Tiện ích không có đích đó ⇒ nút mờ. Mỗi lần bấm gọi script (không lấy bản dịch / lỗi đã nhớ).
/// - Đang chạy: viền màu nhấn ở nút vừa bấm, nút khác chờ; `isBusy` cho chỗ gọi thay nút xoá bằng vòng xoay + làm mờ chữ
///   cũ. Lỗi ⇒ toast, ô nghĩa giữ nguyên. Phần chọn đổi giữa chừng / rời màn ⇒ bỏ kết quả.
/// - Mọi nút có mặt ngay từ đầu; đọc danh sách ngôn ngữ của tiện ích xong chỉ đổi mờ / rõ (luật "thành phần cố định").
struct MeaningTranslateButtonRow: View {
    enum Action: Equatable {
        case quickTranslator
        case phonetic(DictEntryEditPhoneticButtons.Kind)
        case extensionEngine(packageId: String, target: MeaningTranslateEngineSupport.Target)
    }

    /// Chữ gốc đang chọn.
    let sourceText: String
    /// Truyện cho QT (từ điển / rule riêng truyện) và cache bản dịch tiện ích; `nil` = chung.
    let bookId: String?
    @Binding var isBusy: Bool
    let onResult: (String) -> Void

    @Environment(\.dictEntryPhoneticAffixes) private var affixSource
    @State private var running: Action?
    @State private var runTask: Task<Void, Never>?
    @State private var runGeneration = 0
    @State private var supports: [String: MeaningTranslateEngineSupport] = [:]

    private static let targets: [MeaningTranslateEngineSupport.Target] = [.english, .vietnamese]

    var body: some View {
        let engines = Self.translateEngines
        let hasText = !sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasHan = TranslateUtils.containsChinese(sourceText)
        HStack(spacing: 4) {
            Rectangle()
                .fill(Color.secondary.opacity(0.35))
                .frame(width: 0.5, height: 18)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    button(.quickTranslator, icon: .app, badge: .quickTranslator,
                           label: "Điền nghĩa QT của phần đang chọn", isEnabled: hasText)
                    HStack(spacing: 0) {
                        ForEach([DictEntryEditPhoneticButtons.Kind.japanese, .english], id: \.self) { kind in
                            button(.phonetic(kind), icon: .phonetic, badge: .phonetic(kind.title),
                                   label: "Điền nghĩa bằng \(kind.noun)", isEnabled: hasHan)
                        }
                    }
                    ForEach(engines, id: \.packageId) { ext in
                        HStack(spacing: 0) {
                            ForEach(Self.targets, id: \.self) { target in
                                // Chưa đọc xong danh sách ngôn ngữ ⇒ coi như dùng được; bấm sẽ đọc rồi mới dịch.
                                let supported = supports[ext.packageId]?.supports(target) ?? true
                                button(.extensionEngine(packageId: ext.packageId, target: target),
                                       icon: .extensionIcon(localPath: ext.localPath, iconUrl: ext.iconUrl),
                                       badge: .target(target),
                                       label: "Dịch phần đang chọn sang \(target.languageName) bằng \(ext.name)",
                                       isEnabled: hasText && supported)
                            }
                        }
                    }
                }
            }
        }
        .task(id: engines.map(\.packageId)) { await loadSupports(for: engines) }
        .onChange(of: sourceText) { _, _ in cancelRun() }
        .onDisappear { cancelRun() }
    }

    /// Tiện ích loại `translate` đã cài, xếp theo tên (như popup dịch).
    @MainActor
    private static var translateEngines: [Extension] {
        ExtensionLibraryRepository.shared.installed
            .filter(TranslationEngineStore.isTranslateExtension)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func button(
        _ action: Action,
        icon: MeaningTranslateButton.Icon,
        badge: MeaningTranslateButton.Badge,
        label: String,
        isEnabled: Bool
    ) -> some View {
        MeaningTranslateButton(
            icon: icon,
            badge: badge,
            accessibilityLabel: label,
            isRunning: running == action,
            isEnabled: isEnabled,
            isLocked: running != nil && running != action
        ) {
            run(action)
        }
    }

    private func loadSupports(for engines: [Extension]) async {
        for ext in engines where supports[ext.packageId] == nil {
            let support = await MeaningTranslateEngineSupport.load(packageId: ext.packageId)
            guard !Task.isCancelled else { return }
            supports[ext.packageId] = support
        }
    }

    // MARK: - Chạy một nút

    private func run(_ action: Action) {
        let source = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty, running == nil else { return }
        // Màn Sửa từ của Lọc name local ⇒ mọi nút chỉ dịch / phiên phần lõi rồi ghép lại tiền tố / hậu tố (1.3.1245).
        let affixes = affixSource?.resolve()
        let parts = LocalNameFilterPhonetic.split(source, affixes: affixes)
        let engine: Extension? = {
            guard case .extensionEngine(let packageId, _) = action else { return nil }
            return Self.translateEngines.first { $0.packageId == packageId }
        }()
        let cachedSupport = engine.flatMap { supports[$0.packageId] }
        let book = bookId
        runGeneration += 1
        let generation = runGeneration
        running = action
        isBusy = true
        runTask = Task { @MainActor in
            let outcome: Result<String?, Error>
            do {
                outcome = .success(try await Self.perform(
                    action, source: source, parts: parts, bookId: book, affixes: affixes, engine: engine,
                    support: cachedSupport
                ))
            } catch {
                outcome = .failure(error)
            }
            // Phần chọn đã đổi / đã rời màn (`cancelRun` tăng lượt) ⇒ bỏ kết quả, không toast.
            guard generation == runGeneration, !Task.isCancelled else { return }
            running = nil
            runTask = nil
            isBusy = false
            finish(action, source: source, parts: parts, engine: engine, outcome: outcome)
        }
    }

    private func cancelRun() {
        guard running != nil || runTask != nil else { return }
        runGeneration += 1
        runTask?.cancel()
        runTask = nil
        running = nil
        isBusy = false
    }

    private static func perform(
        _ action: Action,
        source: String,
        parts: LocalNameFilterPhonetic.Split,
        bookId: String?,
        affixes: LocalNameFilterPhonetic.Affixes?,
        engine: Extension?,
        support: MeaningTranslateEngineSupport?
    ) async throws -> String? {
        switch action {
        case .quickTranslator:
            let core = parts.core
            let text = await Task.detached(priority: .userInitiated) {
                TranslateUtils.translateTerm(core, bookId: bookId)
            }.value
            return reassemble(text, parts: parts)
        case .phonetic(let kind):
            return try await DictEntryEditPhoneticButtons.transliterate(
                source, kind: kind, affixes: affixes, bookId: bookId
            )
        case .extensionEngine(let packageId, let target):
            guard engine != nil else { return nil }
            let resolved: MeaningTranslateEngineSupport
            if let support {
                resolved = support
            } else {
                resolved = await MeaningTranslateEngineSupport.load(packageId: packageId)
            }
            guard let from = resolved.from, let to = resolved.languageId(for: target) else { return nil }
            let job = TranslationExtensionRunner.Job(
                packageId: packageId, bookId: bookId ?? "", from: from, to: to, source: .untagged
            )
            let text = try await TranslationExtensionRunner.translateText(parts.core, job: job, bypassCache: true)
            return reassemble(text, parts: parts)
        }
    }

    /// Bản dịch của lõi ⇒ gắn lại nghĩa tiền tố / hậu tố như nút Nhật / Anh (`Split.assemble`). Không bóc được gì ⇒ trả
    /// nguyên bản dịch của cả phần chọn; lõi dịch ra rỗng ⇒ `nil` (nơi gọi báo không dịch được).
    private static func reassemble(_ text: String?, parts: LocalNameFilterPhonetic.Split) -> String? {
        guard parts.isAffixed else { return text }
        guard let core = text?.trimmingCharacters(in: .whitespacesAndNewlines), !core.isEmpty else { return nil }
        return parts.assemble(core)
    }

    private func finish(
        _ action: Action,
        source: String,
        parts: LocalNameFilterPhonetic.Split,
        engine: Extension?,
        outcome: Result<String?, Error>
    ) {
        switch outcome {
        case .success(let text?) where !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty:
            let coreNote = parts.isAffixed ? " (lõi \(parts.core))" : ""
            switch action {
            case .extensionEngine(_, let target):
                let name = engine?.name ?? "Tiện ích"
                AppLogger.shared.log("🌐 [MeaningTranslate] \(name) → \(target.badgeText): \(source)\(coreNote) ⇒ \(text)")
            case .quickTranslator where parts.isAffixed:
                AppLogger.shared.log("🌐 [MeaningTranslate] QT: \(source)\(coreNote) ⇒ \(text)")
            default:
                break
            }
            onResult(text)
        case .success:
            switch action {
            case .quickTranslator:
                ToastManager.shared.show(message: "Không dịch QT được \(source)", type: .info)
            case .phonetic(let kind):
                ToastManager.shared.show(message: "Không \(kind.noun) được \(source)", type: .info)
            case .extensionEngine(_, let target):
                let name = engine?.name ?? "Tiện ích"
                ToastManager.shared.show(message: "\(name) không dịch sang \(target.languageName) được", type: .info)
            }
        case .failure(let error):
            if error is CancellationError { return }
            switch action {
            case .quickTranslator:
                break
            case .phonetic(let kind):
                let data = kind == .japanese ? "bảng tên Nhật" : "mô hình đoán tên Latin"
                AppLogger.shared.log("❌ [DictEdit] Không nạp được \(data) cho \(kind.noun): \(error.localizedDescription)")
                ToastManager.shared.show(
                    message: kind == .japanese ? "Không tải được bảng tên Nhật" : "Không tải được mô hình phiên âm Anh",
                    type: .error
                )
            case .extensionEngine(_, let target):
                let name = engine?.name ?? "Tiện ích"
                let message = TranslationExtensionResultParser.shortMessage(for: error)
                AppLogger.shared.log("❌ [MeaningTranslate] \(name) → \(target.badgeText): \(message)")
                ToastManager.shared.show(message: "\(name): \(message)", type: .error)
            }
        }
    }
}

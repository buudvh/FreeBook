import SwiftUI

/// Hai nút **"Nhật" | "Anh"** cuối hàng aa…AA của màn Sửa từ chế độ từ điển (1.3.1181, anh Bửu: "Thêm 2 dịch sang phiên âm
/// nhật/anh trong sửa từ"; mockup duyệt 2026-12-01): bấm ⇒ phiên âm **phần chữ đang chọn** (`saveTargetKey`) rồi điền ô nghĩa
/// như người dùng gõ (`editMeaning` — tính là đã sửa, aa…AA dùng tiếp được). Nhật = bảng tên Nhật, Anh = mô hình đoán tên
/// Latin (`LocalNameFilterPhonetic`). Có ở mọi màn Sửa từ kiểu từ điển (VP / Name, duyệt name AI và lọc local, Pronouns);
/// chế độ danh sách (Hậu tố, Tiền tố, Họ…) giữ chỗ đó cho cụm R | C (`DictEntryEditListMode.caseRowTrailing`).
///
/// Cùng dáng `TextCaseButtonGroup` (chữ 12pt nửa đậm, cao 26, nền xám mờ, vạch ngăn). Phần chọn không có chữ Hán ⇒ mờ, không
/// bấm được. Đang phiên ⇒ vòng xoay ở nút đó, cả cụm khoá. Không phiên được ⇒ toast, ô nghĩa giữ nguyên.
struct DictEntryEditPhoneticButtons: View {
    private enum Kind {
        case japanese, english

        var title: String { self == .japanese ? "Nhật" : "Anh" }
        var noun: String { self == .japanese ? "phiên âm Nhật" : "phiên âm Anh" }
    }

    /// Nguồn tiền tố / hậu tố cần bóc trước khi phiên âm (1.3.1187): màn duyệt Lọc name local đặt qua
    /// `.environment(\.dictEntryPhoneticAffixes, …)`; nơi khác không đặt ⇒ phiên cả phần chọn như cũ. Hỏi **lúc bấm** — công
    /// tắc "Tiền tố" / "Hậu tố" và danh sách có thể đổi trong lúc màn Sửa từ đang mở; trả `nil` = không bóc gì.
    struct AffixSource {
        let resolve: () -> LocalNameFilterPhonetic.Affixes?

        fileprivate struct EnvironmentKeyType: EnvironmentKey {
            static let defaultValue: AffixSource? = nil
        }
    }

    /// Phần chữ đang chọn ở màn Sửa từ.
    let text: String
    let onResult: (String) -> Void

    @Environment(\.dictEntryPhoneticAffixes) private var affixSource
    @State private var busy: Kind? = nil

    var body: some View {
        let isEnabled = TranslateUtils.containsChinese(text)
        HStack(spacing: 0) {
            button(.japanese)
            Rectangle()
                .fill(Color.secondary.opacity(0.35))
                .frame(width: 0.5, height: 14)
            button(.english)
        }
        .background(Color.secondary.opacity(0.12))
        .cornerRadius(5)
        .disabled(!isEnabled || busy != nil)
        .opacity(isEnabled ? 1 : 0.4)
    }

    private func button(_ kind: Kind) -> some View {
        Button {
            run(kind)
        } label: {
            ZStack {
                // Giữ bề rộng của chữ khi đang xoay — hàng aa…AA không nhảy.
                Text(kind.title)
                    .font(.system(size: 12, weight: .semibold))
                    .opacity(busy == kind ? 0 : 1)
                if busy == kind { ProgressView().controlSize(.mini) }
            }
            .foregroundColor(.primary)
            .padding(.horizontal, 8)
            .frame(height: 26)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Điền nghĩa bằng \(kind.noun)")
    }

    private func run(_ kind: Kind) {
        let source = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty else { return }
        let affixes = affixSource?.resolve()
        busy = kind
        Task { @MainActor in
            var result: String?
            var failure: String?
            switch kind {
            case .japanese:
                result = await Task.detached(priority: .userInitiated) {
                    LocalNameFilterPhonetic.japanese(source, affixes: affixes)
                }.value
            case .english:
                do {
                    result = try await LocalNameFilterPhonetic.english(source, affixes: affixes)
                } catch {
                    failure = error.localizedDescription
                }
            }
            busy = nil
            if let result {
                let split = LocalNameFilterPhonetic.split(source, affixes: affixes)
                let coreNote = split.isAffixed ? " (lõi \(split.core))" : ""
                AppLogger.shared.log("🔤 [DictEdit] \(kind.noun.capitalized) \(source)\(coreNote) ⇒ \(result)")
                onResult(result)
            } else if let failure {
                AppLogger.shared.log("❌ [DictEdit] Không nạp được mô hình đoán tên Latin cho phiên âm Anh: \(failure)")
                ToastManager.shared.show(message: "Không tải được mô hình phiên âm Anh", type: .error)
            } else {
                ToastManager.shared.show(message: "Không \(kind.noun) được \(source)", type: .info)
            }
        }
    }
}

extension EnvironmentValues {
    var dictEntryPhoneticAffixes: DictEntryEditPhoneticButtons.AffixSource? {
        get { self[DictEntryEditPhoneticButtons.AffixSource.EnvironmentKeyType.self] }
        set { self[DictEntryEditPhoneticButtons.AffixSource.EnvironmentKeyType.self] = newValue }
    }
}

extension DictEntryEditSheet {
    /// Cuối hàng aa…AA: chế độ danh sách ⇒ cụm của danh sách (R | C); chế độ từ điển ⇒ nút "Nhật" | "Anh".
    @ViewBuilder
    var caseRowTrailingView: some View {
        if let trailing = listMode?.caseRowTrailing {
            trailing
        } else if listMode == nil {
            DictEntryEditPhoneticButtons(text: saveTargetKey) { editMeaning($0) }
        }
    }
}

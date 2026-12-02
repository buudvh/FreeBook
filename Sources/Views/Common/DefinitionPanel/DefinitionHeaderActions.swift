import SwiftUI

/// Cụm nút góc trên phải của **panel Dịch** (Reader, truyện tranh — `ReaderDefinitionOverlayView`) và **màn Sửa từ / Thêm
/// từ** (`DictEntryEditSheet`), 1.3.1205 — anh Bửu duyệt mockup https://claude.ai/artifact/UfYyo4ohGyp4dYYSQxNewb
/// ("Tôi muốn thêm 1 nút copy từ gốc đã chọn", "Phần tìm kiếm nhanh … nằm ở góc trên"):
/// - ⧉ chép **chữ gốc đang chọn** (`ClipboardCopier`, toast "Đã chép …");
/// - "🔍 Tra ⌄" mở menu công cụ tra cứu của người dùng (`SearchEngine.loadEngines()`) + "Sửa danh sách".
///
/// Thay dải nút tra cứu cuối panel cũ: menu nổi lên trên, không chèn hàng nào (luật "thành phần cố định" —
/// `ui-conventions.md` › "Luật thiết kế màn / sheet").
struct DefinitionHeaderActions: View {
    /// Chữ gốc đang chọn — chép bằng ⧉.
    let copyText: String
    let engines: [SearchEngine]
    let onLookup: (SearchEngine) -> Void
    let onEditEngines: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            Button(action: copySelection) {
                AppGlyph.copy.image(size: 17)
                    .foregroundColor(.primary)
                    .frame(width: 32, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Chép chữ gốc đang chọn")

            Menu {
                ForEach(engines) { engine in
                    Button { onLookup(engine) } label: { Label(engine.name, systemImage: "safari") }
                }
                if !engines.isEmpty { Divider() }
                Button(action: onEditEngines) { Label("Sửa danh sách", systemImage: "gearshape") }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Tra")
                        .font(.system(size: 13, weight: .semibold))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundColor(.primary)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .overlay(Capsule().stroke(Color.primary.opacity(0.25), lineWidth: 1))
                .contentShape(Capsule())
            }
            .menuOrder(.fixed)
            .accessibilityLabel("Tra cứu chữ gốc đang chọn")
        }
    }

    private func copySelection() {
        let text = copyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        ClipboardCopier.copy(text, message: "Đã chép \(text)")
    }
}

extension View {
    /// Nền thẻ của panel Dịch / màn Sửa từ (1.3.1205): ô mờ bo 12 — câu gốc + token, ô nghĩa + aa…AA, thẻ Rule.
    func definitionCard() -> some View {
        background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
    }

    /// Nhãn đầu hàng ("Nghĩa", "Rule") của panel Dịch / màn Sửa từ — cùng bề ngang để chip hai hàng thẳng cột.
    func definitionRowLabel() -> some View {
        font(.system(size: 11, weight: .semibold))
            .foregroundColor(.secondary)
            .frame(width: 36, alignment: .leading)
    }
}

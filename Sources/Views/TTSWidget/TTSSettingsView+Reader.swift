import SwiftUI

/// Hàng **"Trình đọc"** của thẻ đầu màn Cài đặt TTS kiểu thẻ: cuối hàng tên ngắn "Siri · Hệ thống Apple",
/// "VieNeu-TTS v3 · Offline"…; bấm mở sheet chọn trình F + ghim (`TTSReaderEnginePickerSheet`, anh Bửu duyệt
/// 20/12/2026) thay menu dài cũ — segmented Tất cả/Yêu thích/Hệ thống/Offline/Online + sao ghim. Thứ tự gốc giữ
/// như cũ (Siri, trình offline theo `OfflineTTSRegistry`, rồi TTS tiện ích đã cài vào nhóm Online). Bên trong vẫn
/// là `tool` (`VieNeu` một mục cho cả Nano lẫn Turbo — model đi theo giọng, 1.3.898).
extension TTSSettingsView {
    var readerMenuRow: some View {
        Button {
            showingReaderEnginePicker = true
        } label: {
            HStack(spacing: 12) {
                Text("Trình đọc")
                    .foregroundColor(.primary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(readerTitle(ttsManager.tool))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(.secondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Trình đọc")
        .accessibilityValue(readerTitle(ttsManager.tool))
    }

    /// Mục của sheet chọn trình: Siri hệ thống, offline theo sổ đăng ký (trình mới tự xuất hiện),
    /// tiện ích TTS đã cài vào nhóm Online (ext mới tự xuất hiện).
    var readerEngineItems: [TTSReaderEnginePickerSheet.Item] {
        [TTSReaderEnginePickerSheet.Item(tool: "system", title: "Siri", group: .system)]
            + OfflineTTSRegistry.all.map {
                TTSReaderEnginePickerSheet.Item(
                    tool: $0.tool,
                    title: Self.shortEngineTitle($0.menuTitle),
                    group: .offline
                )
            }
            + ttsExtensions.map {
                TTSReaderEnginePickerSheet.Item(tool: $0.packageId, title: $0.name, group: .online)
            }
    }

    /// Tên ngắn trên hàng sheet: bỏ hậu tố "(Offline)" / "(Piper Offline)" khỏi nhãn menu đầy đủ.
    private static func shortEngineTitle(_ menuTitle: String) -> String {
        guard let openParen = menuTitle.firstIndex(of: "(") else { return menuTitle }
        return String(menuTitle[..<openParen]).trimmingCharacters(in: .whitespaces)
    }

    /// Chữ cuối hàng "Trình đọc".
    private func readerTitle(_ tool: String) -> String {
        switch tool {
        case "system": return "Siri · Hệ thống Apple"
        default: return OfflineTTSRegistry.descriptor(tool: tool)?.rowTitle ?? extensionName(tool)
        }
    }

    /// Tên trình đọc ngắn cho tiêu đề mục của trang "Bộ đệm & tải trước".
    var readerShortName: String {
        switch ttsManager.tool {
        case "system": return "Siri"
        default:
            return OfflineTTSRegistry.descriptor(tool: ttsManager.tool)?.shortName
                ?? extensionName(ttsManager.tool)
        }
    }

    /// Tên tiện ích theo `packageId` — tiện ích đã gỡ khỏi kho thì hiện `packageId`.
    private func extensionName(_ packageId: String) -> String {
        allExtensions.first(where: { $0.packageId == packageId })?.name ?? packageId
    }
}

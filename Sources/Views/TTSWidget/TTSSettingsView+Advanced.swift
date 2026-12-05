import SwiftUI

/// Mục **"Nâng cao"** của màn Cài đặt TTS kiểu thẻ (2026-12-05, mockup anh Bửu duyệt) — lối vào trang cài đặt riêng của
/// trình đọc ("Cài đặt VieNeu TTS", "Cài đặt NghiTTS", "Cấu hình tiện ích") + bộ đệm ("Tải trước dữ liệu" cũ):
/// - trình đọc có **một** thiết lập bộ đệm (Siri, vtts, TTS tiện ích tự khai cả số đoạn lẫn độ dài) ⇒ hàng stepper nằm thẳng
///   trong mục, ↺ trên tiêu đề = "Đặt lại" cũ;
/// - từ **hai** thiết lập ⇒ hàng "Bộ đệm & tải trước ›" sang trang con `TTSBufferSettingsView` (↺ ở header trang đó).
///
/// Danh sách thiết lập theo trình đọc: `TTSBufferSettingRows.kinds(tool:preloadSize:maxLength:)`.
extension TTSSettingsView {
    var advancedSection: some View {
        let params = currentExtParams
        let kinds = TTSBufferSettingRows.kinds(tool: ttsManager.tool, preloadSize: params.preloadSize, maxLength: params.maxLength)
        let bufferIsInline = kinds.count < 2
        let manager = ttsManager
        let reset: (() -> Void)? = bufferIsInline ? { manager.resetPrefetchSettings() } : nil
        return Section {
            readerSettingsEntry
            if bufferIsInline {
                TTSBufferSettingRows(kinds: kinds, showsIcons: true)
            } else {
                NavigationLink(destination: TTSBufferSettingsView(kinds: kinds, readerName: readerShortName)) {
                    TTSSettingsIconLabel("Bộ đệm & tải trước", icon: .system("speedometer"))
                }
            }
        } header: {
            TTSSettingsSectionHeader(
                "Nâng cao",
                help: advancedHelpParagraphs,
                resetLabel: "Đặt lại bộ đệm và tải trước",
                onReset: reset
            )
        }
    }

    /// Lối vào trang cài đặt riêng của trình đọc — Siri và vtts không có.
    @ViewBuilder
    private var readerSettingsEntry: some View {
        let tool = ttsManager.tool
        if tool == "vieneu" {
            NavigationLink(destination: VieNeuTTSSettingsView()) {
                TTSSettingsIconLabel("Cài đặt VieNeu TTS", icon: .system("slider.horizontal.3"))
            }
        } else if tool == "nghitts" {
            NavigationLink(destination: NghiTTSSettingsHubView()) {
                TTSSettingsIconLabel("Cài đặt NghiTTS", icon: .system("slider.horizontal.3"))
            }
        } else if TTSManager.isExtensionTool(tool),
                  let ext = allExtensions.first(where: { $0.packageId == tool }) {
            Button { selectedExtForConfig = ext } label: {
                HStack(spacing: 12) {
                    TTSSettingsIconLabel("Cấu hình tiện ích", icon: .system("slider.horizontal.3"))
                    Spacer(minLength: 8)
                    TTSSettingsIconLabel.disclosure
                }
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Cấu hình tiện ích \(ext.name)")
        }
    }

    private var advancedHelpParagraphs: [LocalizedStringKey] {
        guard ttsManager.tool == "vieneu" else { return [] }
        return [
            VieNeuReaderManagementRows.engineConfigHelp,
            "**Bộ đệm & tải trước**: số đoạn nạp sẵn, độ dài mỗi đoạn và ngưỡng nạp thêm — mở trang riêng."
        ]
    }
}

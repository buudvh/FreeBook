import SwiftUI

/// Trang con **"Bộ đệm & tải trước"** của Cài đặt TTS (2026-12-05, mockup anh Bửu duyệt) — mở từ mục "Nâng cao" khi trình
/// đọc có từ hai thiết lập bộ đệm trở lên (VieNeu, NghiTTS, phần lớn TTS tiện ích). Một thẻ: tiêu đề mục là tên trình đọc +
/// nút "?", các hàng stepper của `TTSBufferSettingRows`; ↺ trên header = "Đặt lại" của Section 5 cũ
/// (`TTSManager.resetPrefetchSettings`, đặt lại đúng engine đang chọn — kể cả `prefetchDelayMs` không hiện ở đây).
struct TTSBufferSettingsView: View {
    let kinds: [TTSBufferSettingRows.Kind]
    /// Tên trình đọc cho tiêu đề mục ("VieNeu-TTS v3", "NghiTTS", tên tiện ích…).
    let readerName: String

    @ObservedObject private var ttsManager = TTSManager.shared

    init(kinds: [TTSBufferSettingRows.Kind], readerName: String) {
        self.kinds = kinds
        self.readerName = readerName
    }

    private var thresholdSeconds: Int {
        Int(ttsManager.tool == "vieneu" ? ttsManager.vieneuSafeCachedTimeThreshold : ttsManager.nghittsSafeCachedTimeThreshold)
    }

    var body: some View {
        Form { Group {
            Section {
                TTSBufferSettingRows(kinds: kinds)
            } header: {
                TTSSettingsSectionHeader(
                    readerName,
                    help: TTSBufferSettingRows.helpParagraphs(kinds: kinds, tool: ttsManager.tool, thresholdSeconds: thresholdSeconds)
                )
            }
        }.glassSheetRows() }
        .backPageTitle("Bộ đệm & tải trước")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    ttsManager.resetPrefetchSettings()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                        .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Đặt lại bộ đệm và tải trước")
            }
        }
    }
}

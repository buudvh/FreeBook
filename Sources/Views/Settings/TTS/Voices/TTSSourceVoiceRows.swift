import SwiftUI

/// Hai hàng **giọng đọc + "Trình đọc"** y như thẻ đầu Cài đặt TTS, nhưng chọn vào `TTSSourceVoiceSelection` thay vì trình
/// đọc truyện: nguồn mẫu nhân bản giọng (`CloneSampleSourceSection`), thuyết minh phim (`VideoDubbingSheet`).
struct TTSSourceVoiceRows: View {
    let selection: TTSSourceVoiceSelection
    /// Nằm trong sheet đo trước (`VStack` các ô) ⇒ mỗi hàng tự vẽ ô; trong `Form` thì không.
    var usesSheetCells = false
    /// Nhớ segment của sheet chọn trình riêng từng chỗ.
    let segmentKey: String

    @ObservedObject private var downloads = ModelDownloadCenter.shared
    @State private var showingEnginePicker = false
    @State private var showingVieNeuPicker = false
    @State private var voicePicker: TTSVoiceEngine?

    var body: some View {
        voiceRow
            .modifier(CellStyle(isCell: usesSheetCells))
        TTSReaderEngineRow(title: TTSReaderEngineItems.rowTitle(selection.tool)) { showingEnginePicker = true }
            .modifier(CellStyle(isCell: usesSheetCells))
            .onAppear {
                CloneSampleSourceCatalog.reloadVoiceLists()
                selection.refresh()
            }
            // Danh sách giọng đọc đĩa / chạy script ở nền ⇒ có dữ liệu mới thì dựng lại danh mục.
            .onChange(of: catalogKey) { _, _ in selection.refresh() }
            .ttsReaderEnginePickerSheet(
                isPresented: $showingEnginePicker,
                segmentKey: segmentKey,
                items: engineItems,
                selection: selection.tool,
                onSelect: { selection.select(tool: $0) }
            )
            .ttsVoicePickerSheet(engine: $voicePicker, source: selection) { selection.refresh() }
            .vieNeuVoicePickerSheet(isPresented: $showingVieNeuPicker, source: selection)
            .onChange(of: showingVieNeuPicker) { _, presented in
                if !presented { selection.refresh() }
            }
    }

    @ViewBuilder
    private var voiceRow: some View {
        if let engine = TTSVoiceEngine(tool: selection.tool) {
            TTSReaderVoiceSummaryRow(engine: engine, voiceId: selection.selected?.kind.voiceId ?? "") {
                voicePicker = engine
            }
        } else {
            VieNeuVoiceSummaryRow(selection: selection.selected?.kind.vieNeuSelection) { showingVieNeuPicker = true }
        }
    }

    private var engineItems: [TTSReaderEnginePickerSheet.Item] {
        TTSReaderEngineItems.system + TTSReaderEngineItems.offline
            + (selection.allowsOnline ? TTSReaderEngineItems.online : [])
    }

    private var catalogKey: [String] {
        let nghi = NghiVoiceDirectory.shared
        let vieNeu = VieNeuVoiceDirectory.shared.snapshot
        let ext = ExtensionTTSVoiceList.shared
        return [
            "\(SiriVoiceList.shared.voices.count)",
            "\(nghi.hasLoaded)|\(nghi.snapshot.bytesById.keys.sorted())",
            "\(vieNeu.isNanoReady)|\(vieNeu.isTurboBaseReady)|\(vieNeu.downloadedTurboVoiceIds.count)"
                + "|\(vieNeu.nanoMine.count)|\(vieNeu.turboMine.count)",
            "\(VttsImportedVoiceRepository.shared.entries.count)"
                + "|\(VttsVoiceDownloadRepository.shared.installedBytes.count)",
            "\(ext.packageId)|\(ext.hasLoaded)|\(ext.voices.count)",
            "\(downloads.isBusy)"
        ]
    }

    private struct CellStyle: ViewModifier {
        let isCell: Bool

        func body(content: Content) -> some View {
            if isCell { content.glassSheetCell() } else { content }
        }
    }
}

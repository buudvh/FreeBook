import SwiftUI
import SwiftData

/// Màn **Cài đặt TTS** — kiểu thẻ (2026-12-05, mockup anh Bửu duyệt): `Form` nhóm thẻ, tiêu đề mục chữ hoa 13 pt, giải thích
/// sau nút "?" (`TTSSettingsSectionHeader`), hàng cao cố định (không hàng nào xổ ra / chèn thêm khi thao tác).
///
/// Thứ tự thẻ: (1) giọng đọc + "Trình đọc" (`+Reader`) + "Giọng riêng cho truyện này" khi đang nghe một truyện
/// (`TTSBookVoiceToggleRow`, 2026-12-15) · (2) "Tốc độ" (`+Speed`) · "Âm lượng" (vtts / NghiTTS / VieNeu,
/// `TTSOfflineVolumeSection`, 1.3.1294) · "Đọc lai Nano · Turbo" (VieNeu) /
/// "Khi giọng online lỗi" (TTS tiện ích) · "Phát âm" (`+Pronunciation`) · "Nâng cao" (`+Advanced`, bộ đệm ở trang con
/// `TTSBufferSettingsView` khi trình đọc có từ hai thiết lập). Mọi cài đặt cũ còn lối vào; khoá / logic không đổi.
struct TTSSettingsView: View {
    /// `true` ⇒ màn gốc của vỏ `TTSSettingsSheet` (từ 2026-12-05 là màn **toàn màn** mở từ "Giọng đọc" của sheet nghe,
    /// không còn là sheet); `false` ⇒ trang đẩy ở tab Cài đặt.
    let isPresentedAsSheet: Bool
    /// Có ⇒ nút ⌄ trước tiêu đề để đóng màn toàn màn (`TTSSettingsSheet` truyền `dismiss` của nó — cover không vuốt đóng
    /// được). `nil` ⇒ không có nút (trang đẩy ở tab Cài đặt đã có nút back).
    var onClose: (() -> Void)? = nil

    @Environment(\.presentationMode) var presentationMode
    @Environment(\.modelContext) private var modelContext
    @ObservedObject var ttsManager = TTSManager.shared

    /// `catalog` (gồm cả nguồn chưa cài) như `@Query` cũ; danh sách chọn engine lọc lại chỉ bản đã cài.
    var allExtensions: [Extension] { ExtensionLibraryRepository.shared.catalog }

    var ttsExtensions: [Extension] {
        ExtensionLibraryRepository.shared.installed.filter { $0.type == ExtensionType.tts }
    }

    /// Mở sheet cấu hình tiện ích — gán từ hàng "Cấu hình tiện ích" của mục Nâng cao (`+Advanced`).
    @State var selectedExtForConfig: Extension? = nil
    /// Sheet "Thay thế ký tự" — mở từ mục Phát âm (`+Pronunciation`).
    @State var showingReplacementManagerSheet = false
    /// `false` khi màn bị gỡ khỏi stack / sheet đóng; vẫn `true` khi chỉ bị trang con hay tab khác che (1.3.897).
    @Environment(\.isPresented) private var isPresented
    /// Tốc độ **tổng hợp** của VieNeu (1.3.465) — đưa thẳng vào model, **nhân** với `ttsManager.speed`
    /// thành tốc độ nghe. `@State` vì thanh trượt cần một giá trị quan sát được; giá trị thật nằm ở
    /// `UserDefaults` và được làm mới trong `refreshVieNeuSettings()` (bài học 1.3.456).
    @State var vieNeuSynthesisSpeed: Double = VieNeuSynthesisPolicy.synthesisSpeed(from: .standard)
    /// Cờ từ điển phiên âm + chế độ đọc chậm của VieNeu + trạng thái "đã tải từ điển", gom vào **một**
    /// `ObservableObject` — xem `VieNeuJapaneseFlags`. "Phiên âm tiếng Nhật" tự giữ trạng thái (`TTSJapaneseTransliterationRow`).
    @StateObject var vieNeuJapaneseFlags = VieNeuJapaneseFlags()
    /// Sheet chọn giọng VieNeu (1.3.900) — gắn ở gốc `Form`, mở từ hàng giọng đọc.
    @State var showingVieNeuVoicePicker = false
    /// Tăng khi sheet chọn giọng VieNeu đóng ⇒ mục "Đọc lai Nano · Turbo" đọc lại trạng thái cặp giọng.
    @State private var vieNeuHybridRefreshToken = 0
    /// Sheet chọn giọng của Siri / NghiTTS / vtts / tiện ích — mở từ hàng giọng đọc.
    @State private var voicePickerEngine: TTSVoiceEngine?
    /// Sheet chọn Trình đọc F + ghim — mở từ hàng "Trình đọc" (`+Reader`).
    @State var showingReaderEnginePicker = false

    private var closeButton: HeaderLeadingIconButton? {
        guard let onClose else { return nil }
        return HeaderLeadingIconButton(systemName: "chevron.down", accessibilityLabel: "Đóng Cài đặt TTS", action: onClose)
    }

    /// Tham số tự khai của TTS tiện ích đang chọn (`preloadSize`, `maxLength`) — quyết định hàng bộ đệm nào hiện.
    var currentExtParams: (preloadSize: Int?, maxLength: Int?) {
        let path = allExtensions.first(where: { $0.packageId == ttsManager.tool })?.localPath ?? ttsManager.extensionLocalPath
        return ttsManager.parseExtensionConfigParams(jsonString: ttsManager.extensionConfigJson, localPath: path)
    }

    var body: some View {
        Form { Group {
            // Thẻ đầu: giọng đọc (bấm ⇒ sheet chọn giọng của trình đọc) + "Trình đọc".
            Section {
                if let engine = TTSVoiceEngine(tool: ttsManager.tool) {
                    TTSReaderVoiceSummaryRow(engine: engine) { voicePickerEngine = engine }
                } else {
                    vieNeuVoicePicker
                }
                readerMenuRow
                // Giọng riêng theo truyện (plan 2026-12-15 mục 16) — chỉ khi đang có phiên nghe một truyện.
                if !ttsManager.playingBookId.isEmpty {
                    TTSBookVoiceToggleRow(bookId: ttsManager.playingBookId)
                }
            }

            speedSection

            // Âm lượng phát của trình đọc offline (1.3.1294) — ngay dưới Tốc độ; Siri / TTS tiện ích không có.
            if let volumeEngine = TTSOfflineVolumeSettings.Engine(rawValue: ttsManager.tool) {
                TTSOfflineVolumeSection(engine: volumeEngine).id(volumeEngine)
            }

            // Đọc lai Nano · Turbo — ngay dưới Tốc độ (1.3.943: chuyển từ Cài đặt VieNeu TTS ra đây).
            if ttsManager.tool == "vieneu" {
                VieNeuHybridSettingsSection(refreshToken: vieNeuHybridRefreshToken)
            }

            // Giọng dự phòng + thử lại / chờ khi trình đọc online lỗi (1.3.945, 1.3.953).
            if TTSOnlineFallbackSettings.isOnlineTool(ttsManager.tool) {
                TTSFallbackVoiceSection()
            }

            pronunciationSection

            advancedSection
        }.glassSheetRows() }
        // Toàn màn từ sheet nghe ⇒ tiêu đề trái, ⌄ trước tiêu đề để đóng (như màn Trợ lý AI); đẩy từ Cài đặt ⇒ tiêu đề giữa.
        .pageTitle("Cài đặt TTS", style: isPresentedAsSheet ? .leading : .centered, leadingIcon: closeButton)
        .onAppear {
            // Phải đọc lại mỗi lần mở màn: `@State` chỉ khởi tạo một lần lúc View dựng ⇒ mở lại từ tab
            // Cài đặt hiện giá trị mặc định thay vì giá trị đã lưu (lỗi 1.3.456).
            refreshVieNeuSettings()
            // Tạm dừng phát để cấu hình — chỉ lần mở đầu; hiện lại sau trang con / đổi tab thì không (1.3.897).
            TTSSettingsPauseSession.begin()
            // Danh sách giọng của trình đọc do hàng giọng đọc tự nạp (`TTSReaderVoiceSummaryRow`).
            if TTSManager.isExtensionTool(ttsManager.tool) {
                if let ext = allExtensions.first(where: { $0.packageId == ttsManager.tool }) {
                    if ttsManager.extensionLocalPath != ext.localPath {
                        ttsManager.extensionLocalPath = ext.localPath
                    }
                    if ttsManager.extensionConfigJson != ext.configJson {
                        ttsManager.extensionConfigJson = ext.configJson
                    }
                }
            }
        }
        .onDisappear {
            // Chỉ cho **trang đẩy** ở tab Cài đặt: `isPresented` còn `true` ⇒ màn chỉ bị che (trang con, đổi tab), chưa
            // đóng ⇒ chưa đọc tiếp; `false` ⇒ bị gỡ khỏi stack ⇒ đọc tiếp (`TTSSettingsPauseSession`). Dạng **sheet** thì
            // vỏ `TTSSettingsSheet` báo kết thúc (1.3.907): ở màn gốc của sheet, `isPresented` không đáng tin lúc đóng.
            AppLogger.shared.log("[TTSSettings] onDisappear isPresented=\(isPresented) sheet=\(isPresentedAsSheet)")
            if !isPresentedAsSheet && !isPresented {
                TTSSettingsPauseSession.finish(caller: "TTSSettingsView.onDisappear")
            }
        }
        .onChange(of: ttsManager.tool) { _, newVal in
            if TTSManager.isExtensionTool(newVal) {
                if let ext = allExtensions.first(where: { $0.packageId == newVal }) {
                    ttsManager.extensionLocalPath = ext.localPath
                    ttsManager.extensionConfigJson = ext.configJson
                }
            } else {
                ttsManager.extensionLocalPath = ""
                ttsManager.extensionConfigJson = "{}"
            }
        }
        .sheet(item: $selectedExtForConfig, onDismiss: { MinimizedSourceCheckCoordinator.shared.screenDidClose(.script, screenId: nil) }) { ext in
            Group {
                ExtensionConfigView(ext: ext)
            }
            .appGlassSheet()
        }
        .vieNeuVoicePickerSheet(isPresented: $showingVieNeuVoicePicker)
        .onChange(of: showingVieNeuVoicePicker) { _, presented in
            if !presented { vieNeuHybridRefreshToken += 1 }
        }
        .ttsVoicePickerSheet(engine: $voicePickerEngine)
        .sheet(isPresented: $showingReaderEnginePicker) {
            Group {
                TTSReaderEnginePickerSheet(
                    items: readerEngineItems,
                    selection: ttsManager.tool,
                    onSelect: { ttsManager.tool = $0 }
                )
                .presentationDragIndicator(.visible)
                // Một nấc cố định (anh Bửu 21/12/2026: "cố định 1 nấc... đừng có nó kéo đc lên large"):
                // danh sách trình cuộn trong nấc này, không kéo sheet lên large được.
                .presentationDetents([.fraction(0.72)])
            }
            .appGlassSheet()
        }
        .sheet(isPresented: $showingReplacementManagerSheet) {
            Group {
                NavigationStack { TTSReplacementManagerView(isPresentedAsSheet: true) }
                    .presentationDragIndicator(.visible)
            }
            .appGlassSheet()
        }
    }
}

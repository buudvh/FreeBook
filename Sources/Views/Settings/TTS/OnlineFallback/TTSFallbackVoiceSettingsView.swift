import SwiftUI

/// Màn **"Giọng dự phòng"** (1.3.945, anh Bửu duyệt mockup: "nav tới màn tương tự chọn engine vieneu hoặc piper tts") — mở từ
/// hàng "Giọng dự phòng" của mục "Khi giọng online lỗi" ở Cài đặt TTS khi trình đọc là TTS tiện ích
/// (`TTSFallbackVoiceSection`). **Kiểu thẻ** như Cài đặt TTS (2026-12-05, anh Bửu: "bạn sót chưa chuẩn hóa cài đặt cho giọng
/// dư phòng của tts online"): các thẻ y như Cài đặt TTS khi engine đó là trình đọc chính, dùng chung các mảnh ở
/// `Views/Settings/TTS/SettingsCard/`:
/// 1. "Trình đọc dự phòng": hàng giọng đọc rồi hàng "Trình đọc" như thẻ đầu Cài đặt TTS, cùng hàng + sheet; sheet chọn
///    trình chỉ có trình offline, thêm "Không dùng" (khi đó không có hàng giọng);
/// 2. "Tốc độ": Tốc độ nghe, VieNeu Nano thêm Tốc độ tổng hợp, vtts thêm Tự đọc nhanh tối đa; ↺ = "Đặt lại" cũ;
///    ngay dưới là thẻ "Âm lượng" (`TTSOfflineVolumeSection`, 1.3.1294 — chung mức với Cài đặt TTS, để kéo cho đều tai với
///    giọng online);
/// 3. "Phát âm": hàng riêng của trình đọc (`TTSReaderPronunciationRows`, chung với Cài đặt TTS) + "Chuẩn hóa cách đọc số";
/// 4. "Nâng cao": Cài đặt VieNeu TTS / Cài đặt NghiTTS (`TTSReaderSettingsLinkRow`) — vtts không có nên không có thẻ.
/// Giải thích chỉ sau nút "?" của từng thẻ.
///
/// Không có: bộ đệm / tải trước (đoạn dự phòng nạp theo cửa sổ của trình đọc online), Cao độ (engine offline không chỉnh
/// được), "Thay thế ký tự" + "Ngắt cụm số" (chung mọi trình đọc, đã ở Cài đặt TTS), "Đọc lai Nano · Turbo", dòng "Turbo theo
/// kịp tới…" dưới thanh Tốc độ.
///
/// Giọng + cài đặt ở đây là **của chính engine** (chung với lúc engine đó là trình đọc chính). Chọn giọng VieNeu ở đây chỉ lưu
/// lựa chọn, **không** chuyển trình đọc chính sang VieNeu (`vieNeuVoicePickerSheet(selectsForFallback: true)`; trang
/// Cài đặt VieNeu TTS mở từ đây cũng vậy). NghiTTS vốn chỉ ghi `nghittsVoice` khi trình đọc không phải NghiTTS. vtts
/// (2026-11-20): giọng chọn ở đây chỉ ghi `vttsVoice` (`TTSManager.selectVttsVoice`).
struct TTSFallbackVoiceSettingsView: View {
    typealias Engine = TTSOnlineFallbackSettings.Engine

    static let helpParagraphs: [LocalizedStringKey] = [
        "Trình đọc online (TTS tiện ích) lỗi hoặc máy mất mạng thì app đọc tiếp bằng trình đọc offline chọn ở đây thay vì dừng. **Không dùng** ⇒ lỗi thì tạm dừng đọc như trước.",
        "Online chỉ chậm thì chưa chuyển hẳn: đoạn đang đọc quá 3 giây chưa có tiếng thì đoạn đó đọc bằng giọng dự phòng, đoạn sau vẫn thử online. Online thử lại 1 lần vẫn lỗi mới chuyển hẳn sang giọng dự phòng.",
        "Đang đọc dự phòng, app thử lại giọng online ở nền (sau 15 giây, giãn dần tới 2 phút; mạng có lại thì thử ngay). Online chạy lại thì tự đọc tiếp bằng giọng online.",
        "Giọng và cài đặt ở đây là **của chính trình đọc đó** — dùng chung khi chọn nó làm trình đọc chính. Đoạn dự phòng chia theo độ dài đoạn của trình đọc online."
    ]

    @State private var engine: Engine? = TTSOnlineFallbackSettings.engine
    @State private var speed: Double = 1.0
    @State private var synthesisSpeed: Double = 1.0
    @StateObject private var japaneseFlags = VieNeuJapaneseFlags()
    @State private var showingVieNeuPicker = false
    @State private var showingEnginePicker = false
    /// Sheet chọn giọng chung của NghiTTS / vtts.
    @State private var voicePicker: TTSVoiceEngine?
    /// Tăng khi sheet chọn giọng VieNeu đóng ⇒ đọc lại model (Nano / Turbo quyết hàng Tốc độ tổng hợp).
    @State private var selectionToken = 0

    var body: some View {
        Form { Group {
            Section {
                if let engine { voiceRow(engine) }
                TTSReaderEngineRow(title: engine.map { TTSReaderEngineItems.rowTitle($0.rawValue) } ?? "Không dùng") {
                    showingEnginePicker = true
                }
            } header: {
                TTSSettingsSectionHeader("Trình đọc dự phòng", help: Self.helpParagraphs)
            }
            if let engine {
                speedSection(engine)
                TTSOfflineVolumeSection(engine: engine).id(engine)
                pronunciationSection(engine)
                if TTSReaderSettingsLinkRow.hasLink(forTool: engine.rawValue) {
                    advancedSection(engine)
                }
            }
        }.glassSheetRows() }
        .backPageTitle("Giọng dự phòng")
        .onAppear(perform: reload)
        .ttsReaderEnginePickerSheet(
            isPresented: $showingEnginePicker,
            segmentKey: "ttsReaderPickerSegment.fallback",
            items: TTSReaderEngineItems.offline.filter { Engine(rawValue: $0.tool) != nil },
            selection: engine?.rawValue ?? "",
            noneTitle: "Không dùng",
            onSelect: { selectEngine(Engine(rawValue: $0)) }
        )
        .vieNeuVoicePickerSheet(isPresented: $showingVieNeuPicker, selectsForFallback: true)
        .ttsVoicePickerSheet(engine: $voicePicker)
        .onChange(of: showingVieNeuPicker) { _, presented in
            if !presented { selectionToken += 1 }
        }
    }

    // MARK: - Trạng thái

    private func selectEngine(_ newValue: Engine?) {
        TTSOnlineFallbackSettings.engine = newValue
        AppLogger.shared.log("[TTSFallback] Chọn trình đọc dự phòng: \(newValue?.title ?? "không dùng")")
        reload()
    }

    private func speedBinding(_ engine: Engine) -> Binding<Double> {
        Binding(
            get: { speed },
            set: { newValue in
                speed = newValue
                TTSOnlineFallbackSettings.setPlaybackSpeed(newValue, for: engine)
            }
        )
    }

    /// `@State` chỉ khởi tạo một lần ⇒ đọc lại mỗi lần màn hiện (bài học 1.3.456).
    private func reload() {
        engine = TTSOnlineFallbackSettings.engine
        if let engine { speed = TTSOnlineFallbackSettings.playbackSpeed(for: engine) }
        synthesisSpeed = VieNeuSynthesisPolicy.synthesisSpeed(from: .standard)
        japaneseFlags.refresh()
        if engine == .vieneu { VieNeuVoiceDirectory.shared.reload() }
    }

    private var isNanoSelected: Bool {
        _ = selectionToken
        return VieNeuModelChoice.current == .nano
    }

    // MARK: - Thẻ

    @ViewBuilder
    private func voiceRow(_ engine: Engine) -> some View {
        switch engine {
        case .vieneu:
            VieNeuVoiceSummaryRow { showingVieNeuPicker = true }
        case .nghitts:
            TTSReaderVoiceSummaryRow(engine: .nghi) { voicePicker = .nghi }
        case .vtts:
            TTSReaderVoiceSummaryRow(engine: .vtts) { voicePicker = .vtts }
        case .vipocket:
            TTSReaderVoiceSummaryRow(engine: .vipocket) { voicePicker = .vipocket }
        case .viettiny:
            TTSReaderVoiceSummaryRow(engine: .viettiny) { voicePicker = .viettiny }
        case .donglao:
            TTSReaderVoiceSummaryRow(engine: .donglao) { voicePicker = .donglao }
        }
    }

    /// Dải và bước như mục Tốc độ của Cài đặt TTS (`TTSSettingsView+Speed`).
    private func speedSection(_ engine: Engine) -> some View {
        Section {
            TTSSettingsSliderRow(
                "Tốc độ nghe",
                value: speedBinding(engine),
                range: TTSSpeedPolicy.playbackRange,
                step: 0.1,
                decimals: 1
            )
            if engine == .vieneu && isNanoSelected {
                // Không truyền `onSaved` (khác Cài đặt TTS, nơi bỏ phần đệm ngay): cài đặt dự phòng nằm trong
                // `TTSSettingsSnapshot` nên đóng Cài đặt là dựng lại đoạn.
                VieNeuSynthesisSpeedRow(synthesisSpeed: $synthesisSpeed, playbackSpeed: speed)
            }
            if engine == .vtts {
                VttsNativeSpeedSliderRow(playbackSpeed: speed)
            }
        } header: {
            TTSSettingsSectionHeader("Tốc độ", help: speedHelp(engine), resetLabel: "Đặt lại tốc độ", onReset: { reset(engine) })
        }
    }

    private func speedHelp(_ engine: Engine) -> [LocalizedStringKey] {
        switch engine {
        case .vieneu: return VieNeuSynthesisSpeedRow.helpParagraphs
        case .vtts: return VttsNativeSpeedSliderRow.helpParagraphs
        case .nghitts, .vipocket, .viettiny, .donglao: return []
        }
    }

    private func pronunciationSection(_ engine: Engine) -> some View {
        Section {
            TTSReaderPronunciationRows(tool: engine.rawValue, vieNeuFlags: japaneseFlags)
            // Công tắc chung của mọi trình đọc offline (cùng hàng ở mục "Phát âm" của Cài đặt TTS).
            TTSNumericNormalizationRow()
        } header: {
            TTSSettingsSectionHeader(
                "Phát âm",
                help: TTSReaderPronunciationRows.helpParagraphs(forTool: engine.rawValue) + TTSNumericNormalizationRow.helpParagraphs
            )
        }
    }

    private func advancedSection(_ engine: Engine) -> some View {
        Section {
            TTSReaderSettingsLinkRow(tool: engine.rawValue, selectsForFallback: true)
        } header: {
            TTSSettingsSectionHeader("Nâng cao", help: engine == .vieneu ? [TTSReaderSettingsLinkRow.vieNeuEngineConfigHelp] : [])
        }
    }

    /// ↺ của thẻ Tốc độ — như nút "Đặt lại" cũ.
    private func reset(_ engine: Engine) {
        speed = 1.0
        TTSOnlineFallbackSettings.setPlaybackSpeed(1.0, for: engine)
        if engine == .vieneu && isNanoSelected { synthesisSpeed = 1.0 }
        if engine == .vtts {
            TTSManager.VttsSettings.resetNativeSpeedMax()
        }
    }
}

import SwiftUI

/// **Sheet chọn giọng** của Siri / NghiTTS / vtts / tiện ích TTS — cùng vỏ với `VieNeuVoicePickerSheet`: tiêu đề
/// "Giọng đọc" + nút "?" (giải thích theo trình đọc), ô "Tìm theo tên giọng" (`VoiceNameSearch`: bỏ dấu, "đ" = "d"), danh
/// sách kính. Mỗi trình đọc một danh sách riêng (`SiriVoicePickerList`, `NghiVoicePickerList`,
/// `VttsVoicePickerList`, `ExtensionVoicePickerList`) — mỗi cái tự giữ `List` và hộp thoại của nó.
///
/// Thử giọng qua `TTSVoicePreviewPlayer`; sheet đóng thì dừng câu thử (`finishSession`).
struct TTSVoicePickerSheet: View {
    let engine: TTSVoiceEngine
    /// Có ⇒ sheet chọn giọng nguồn, không đụng giọng của trình đọc (`TTSSourceVoiceSelection`).
    var source: TTSSourceVoiceSelection? = nil

    @State private var query = ""

    private var preview: TTSVoicePreviewPlayer { .shared }

    var body: some View {
        NavigationStack {
            content
                .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Tìm theo tên giọng")
                .pageTitle("Giọng đọc", help: engine.helpText)
        }
        .onDisappear { preview.finishSession() }
        .onChange(of: preview.failureToken) { _, _ in
            ToastManager.shared.show(message: preview.failureMessage, type: .error)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch engine {
        case .siri:
            SiriVoicePickerList(query: query, source: source)
        case .nghi:
            NghiVoicePickerList(query: query, source: source)
        case .vtts:
            VttsVoicePickerList(query: query, source: source)
        case .vipocket:
            ViPocketVoicePickerList(query: query, source: source)
        case .viettiny:
            VietTinyVoicePickerList(query: query, source: source)
        case .donglao:
            DongLaoVoicePickerList(query: query, source: source)
        case .ext(let packageId):
            ExtensionVoicePickerList(packageId: packageId, query: query, source: source)
        }
    }
}

extension View {
    /// Trình bày sheet chọn giọng chung (kính, vuốt xuống đóng) cho trình đọc `engine` — `nil` ⇒ đóng.
    func ttsVoicePickerSheet(
        engine: Binding<TTSVoiceEngine?>, source: TTSSourceVoiceSelection? = nil, onDismiss: (() -> Void)? = nil
    ) -> some View {
        sheet(item: engine, onDismiss: onDismiss) { engine in
            Group {
                TTSVoicePickerSheet(engine: engine, source: source)
                    .presentationDragIndicator(.visible)
            }
            .appGlassSheet()
        }
    }
}

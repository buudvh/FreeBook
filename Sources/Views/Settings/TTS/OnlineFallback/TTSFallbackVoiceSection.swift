import SwiftUI

/// Mục **"Khi giọng online lỗi"** của Cài đặt TTS (1.3.945) — chỉ khi trình đọc là TTS tiện ích, dưới mục "Tốc độ". Từ bản
/// kiểu thẻ (2026-12-05, mockup anh Bửu duyệt) gộp luôn mục "TTS online" cũ (1.3.953, `TTSOnlineSynthesisSection` đã bỏ):
/// 1. "Giọng dự phòng ›" ⇒ màn `TTSFallbackVoiceSettingsView`, chữ phụ là giọng dự phòng hoặc "Không dùng";
/// 2. "Số lần thử lại" (`TTSOnlineSynthesisSettings.storedRetryCount`) — có giọng dự phòng thì khoá ở
///    `fallbackRetryCount` (1, 1.3.960);
/// 3. "Chờ mỗi lượt" — timeout mỗi lượt thử (`storedTimeoutSeconds`), luôn sửa được.
/// Giải thích sau nút "?".
struct TTSFallbackVoiceSection: View {
    /// Tăng mỗi lần mục hiện lại (quay về từ màn "Giọng dự phòng") ⇒ đọc lại chữ phụ.
    @State private var refreshToken = 0
    @State private var retryCount = TTSOnlineSynthesisSettings.storedRetryCount
    @State private var timeoutSeconds = TTSOnlineSynthesisSettings.storedTimeoutSeconds
    /// Đọc qua `@AppStorage` để chọn / bỏ giọng dự phòng ở màn "Giọng dự phòng" rồi quay lại là hàng thử lại vẽ lại ngay —
    /// đọc thẳng `UserDefaults` trong `body` thì không ai báo đổi (1.3.960).
    @AppStorage(TTSOnlineFallbackSettings.toolKey) private var fallbackTool = ""

    private var hasFallback: Bool { TTSOnlineFallbackSettings.Engine(rawValue: fallbackTool) != nil }

    /// Đoạn giải thích sau nút "?" — câu đầu của màn Giọng dự phòng (các câu còn lại ở chính màn đó) + phần thử lại của
    /// mục "TTS online" cũ.
    static let helpParagraphs: [LocalizedStringKey] = [
        "Trình đọc online (TTS tiện ích) lỗi hoặc máy mất mạng thì app đọc tiếp bằng trình đọc offline chọn ở **Giọng dự phòng** thay vì dừng. **Không dùng** ⇒ lỗi thì tạm dừng đọc như trước.",
        "Lỗi thì thử lại số lần đã đặt. Mỗi lượt thử có tối đa số giây đã đặt; hết giờ thì coi như lỗi rồi thử lượt tiếp nếu còn.",
        "Không có giọng dự phòng: số lần thử lại chỉ áp cho đoạn đang đọc, đoạn nạp trước thử một lần rồi bỏ.",
        "Đã chọn giọng dự phòng offline: thử lại cố định 1 lần, áp cho cả đoạn nạp trước. Đoạn đang đọc quá 3 giây chưa có tiếng thì app đọc song song bằng giọng dự phòng — bên nào xong trước phát bên đó. Chỉ khi online hết lượt thử hoặc máy mất mạng mới chuyển hẳn sang giọng dự phòng."
    ]

    var body: some View {
        Section {
            NavigationLink(destination: TTSFallbackVoiceSettingsView()) {
                HStack(spacing: 12) {
                    TTSSettingsIconLabel("Giọng dự phòng", icon: .system("lifepreserver"))
                    Spacer(minLength: 8)
                    Text(summary)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            .onAppear {
                // Tên giọng VieNeu nằm trong thư mục giọng — trình đọc chính là online thì chưa ai nạp.
                if TTSOnlineFallbackSettings.engine == .vieneu { VieNeuVoiceDirectory.shared.reload() }
                refreshToken += 1
            }

            TTSSettingsStepperRow(
                "Số lần thử lại",
                icon: .system("arrow.clockwise"),
                valueText: "\(hasFallback ? TTSOnlineSynthesisSettings.fallbackRetryCount : retryCount)",
                value: retryBinding,
                range: TTSOnlineSynthesisSettings.retryRange
            )
            .disabled(hasFallback)

            TTSSettingsStepperRow(
                "Chờ mỗi lượt",
                icon: .system("timer"),
                valueText: "\(timeoutSeconds) giây",
                value: timeoutBinding,
                range: TTSOnlineSynthesisSettings.timeoutRange
            )
        } header: {
            TTSSettingsSectionHeader("Khi giọng online lỗi", help: Self.helpParagraphs)
        }
    }

    private var summary: String {
        _ = refreshToken
        guard let engine = TTSOnlineFallbackSettings.engine else { return "Không dùng" }
        return TTSManager.onlineFallbackVoiceTitle(for: engine)
    }

    private var retryBinding: Binding<Int> {
        Binding(
            get: { retryCount },
            set: { newValue in
                retryCount = newValue
                TTSOnlineSynthesisSettings.storedRetryCount = newValue
            }
        )
    }

    private var timeoutBinding: Binding<Int> {
        Binding(
            get: { timeoutSeconds },
            set: { newValue in
                timeoutSeconds = newValue
                TTSOnlineSynthesisSettings.storedTimeoutSeconds = newValue
            }
        )
    }
}

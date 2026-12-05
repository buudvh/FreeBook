import SwiftUI

/// Hàng gộp **"Từ điển phiên âm … · Bật ›"** của mục Phát âm (Cài đặt TTS kiểu thẻ, 2026-12-05, mockup anh Bửu duyệt) cho
/// vtts / Siri / TTS tiện ích: trước là hai hàng (lối vào + công tắc "Áp dụng…"); nay công tắc nằm **đầu trang từ điển**
/// (`VttsPhoneticDictionaryView`, `TTSToolPhoneticDictionaryView`), hàng này chỉ hiện trạng thái Bật / Tắt.
///
/// Trạng thái đọc thẳng `UserDefaults` trong `body` (`isEnabled`) + tăng `refreshToken` mỗi lần hàng hiện lại (quay về từ
/// trang từ điển) để vẽ lại — khoá theo trình đọc có dấu chấm nên `@AppStorage` không báo đổi, và `@State` khởi tạo một lần
/// thì hiện giá trị cũ (bài học 1.3.456). Khuôn `TTSFallbackVoiceSection`.
struct TTSPhoneticDictionaryLinkRow<Destination: View>: View {
    let title: String
    let isEnabled: () -> Bool
    let destination: () -> Destination
    @State private var refreshToken = 0

    /// Một câu thêm vào đoạn giải thích của nút "?" — công tắc đã dời vào trang từ điển.
    static var switchNote: LocalizedStringKey {
        "Chạm hàng từ điển phiên âm để mở danh sách; công tắc **Áp dụng** nằm đầu trang đó."
    }

    init(_ title: String, isEnabled: @escaping () -> Bool, @ViewBuilder destination: @escaping () -> Destination) {
        self.title = title
        self.isEnabled = isEnabled
        self.destination = destination
    }

    var body: some View {
        let _ = refreshToken
        let enabled = isEnabled()
        NavigationLink(destination: destination()) {
            HStack(spacing: 12) {
                TTSSettingsIconLabel(title, icon: .system("character.book.closed"))
                Spacer(minLength: 8)
                Text(enabled ? "Bật" : "Tắt")
                    .foregroundColor(.secondary)
            }
        }
        .accessibilityValue(enabled ? "Bật" : "Tắt")
        .onAppear { refreshToken += 1 }
    }
}

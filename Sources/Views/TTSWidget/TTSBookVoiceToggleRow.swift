import SwiftUI

/// Công tắc **"Giọng riêng cho truyện này"** ở thẻ đầu Cài đặt TTS, ngay dưới "Trình đọc" (2026-12-15, plan mục 16 — anh Bửu
/// chọn công tắc theo truyện). Chỉ hiện khi đang có phiên nghe một truyện (`bookId` khác rỗng).
/// - Bật ⇒ trình đọc + giọng + tốc độ đang dùng thành bản riêng của truyện; đổi gì sau đó khi nghe truyện này chỉ áp cho nó,
///   cài đặt chung giữ nguyên.
/// - Tắt ⇒ xoá bản riêng, về cài đặt chung ngay (hàng giọng / trình đọc / tốc độ phía trên đổi theo).
/// Logic ở `TTSManager+BookVoice`, lưu ở `TTSBookVoiceStore`.
///
/// Không observe `TTSManager`: trạng thái bật đọc từ kho lúc hiện / đổi truyện; `bookId` do `TTSSettingsView` truyền. Dòng phụ
/// cố định một dòng, chỉ đổi chữ tại chỗ (hàng không đổi cao khi bật / tắt).
struct TTSBookVoiceToggleRow: View {
    let bookId: String

    @State private var isOn = false

    var body: some View {
        Toggle(isOn: Binding(get: { isOn }, set: { setEnabled($0) })) {
            HStack(spacing: 12) {
                TTSSettingsIconLabel.tile(.system("person.crop.circle.badge.checkmark"))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Giọng riêng cho truyện này")
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Text(isOn ? "Trình đọc, giọng, tốc độ chỉ áp cho truyện này" : "Đang dùng cài đặt chung")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            }
        }
        .onAppear { isOn = TTSManager.shared.isBookVoiceEnabled(bookId: bookId) }
        .onChange(of: bookId) { _, newBookId in
            isOn = TTSManager.shared.isBookVoiceEnabled(bookId: newBookId)
        }
    }

    private func setEnabled(_ newValue: Bool) {
        guard newValue != isOn else { return }
        isOn = newValue
        TTSManager.shared.setBookVoiceEnabled(newValue, bookId: bookId)
    }
}

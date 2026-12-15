import SwiftUI
import UIKit

/// Popup **Hẹn giờ tắt** của TTS giữa màn (2026-12-05, anh Bửu: "tách hẳn màn hẹn giờ và màn mục lục ra", "hẹn giờ hiển
/// thị kiểu popup đi", "thêm header để hiển thị thời gian còn lại và hủy. header nhỏ thôi" — duyệt mockup
/// https://claude.ai/artifact/EybPZ7G447FMUWmHk5RXrM). Mở bằng ⏱ của sheet nghe mini qua `.ttsSleepTimerPopup(isPresented:)`
/// (`TTSSleepTimerPopupModifier`) — đừng dựng view này trực tiếp.
///
/// Vì sao popup chứ không sheet: sheet Hẹn giờ · mục lục cũ (`.fittedSheet` 710) bị đầu dò đo nhầm khung trang ngang của
/// `TabView(.page)` ⇒ số nhớ tăng ~34 mỗi lần mở tới toàn màn ⇒ iOS đẩy sheet nghe phía dưới lùi ra sau (thu nhỏ), đóng thì
/// phóng lại ⇒ giật. Popup nằm trên `fullScreenCover` nền trong, không làm sheet dưới lùi.
///
/// - Lớp tối 45% phủ cả màn, chạm ra ngoài thẻ ⇒ đóng (dáng `SaveChoicePopup`: thẻ kính bo 16, hiện mờ dần + phóng nhẹ).
/// - Thẻ rộng tối đa 360: header nhỏ cao 32 (đồng hồ + "Hẹn giờ tắt" / "Còn m:ss" / "Dừng khi hết chương" / "Dừng sau N
///   chương · còn R"; bên phải viên "Hủy" khi đang hẹn, chữ mờ "Chưa hẹn" khi chưa) + lưới mốc + khối "Hết nhiều chương"
///   (2 / 3 / 5 / 10, 2026-12-15 — chương đang nghe dở là chương thứ nhất) + khối tuỳ chỉnh (`SleepTimerOptionsView`,
///   `scrolls: false`).
/// - Chọn mốc / "Hẹn giờ N phút" ⇒ hẹn rồi đóng popup. "Hủy" ⇒ huỷ hẹn giờ, popup **vẫn mở** để chọn mốc khác.
/// - Chữ header lấy theo `timerMode`, không theo `sleepTimerBadgeText` (badge ghi "Hết bài" cho kiểu hết chương).
/// - Không observe `TTSManager`: hẹn giờ đọc qua `TTSWidgetStateReader` (đếm ngược từng giây chỉ vẽ lại popup).
struct TTSSleepTimerPopup: View {
    /// Đóng popup (chỗ trình bày đóng `fullScreenCover`, không hiệu ứng trượt).
    let onClose: () -> Void

    @StateObject private var ttsState = TTSWidgetStateReader()
    @State private var customMinutes: Double = 90
    @State private var appeared = false

    private static let cardMaxWidth: CGFloat = 360
    private static let headerHeight: CGFloat = 32
    private static let cornerRadius: CGFloat = 16

    var body: some View {
        ZStack {
            Color.black
                .opacity(appeared ? 0.45 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: onClose)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("Đóng hẹn giờ")

            card
                .frame(maxWidth: Self.cardMaxWidth)
                .padding(.horizontal, 16)
                .padding(.vertical, 24)
                .scaleEffect(appeared ? 1 : 0.94)
                .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            if case .minutes(let minutes) = ttsState.snapshot.timerMode { customMinutes = Double(minutes) }
            withAnimation(.easeOut(duration: 0.18)) { appeared = true }
        }
        .appAccentTint()
    }

    /// Thẻ cao đúng nội dung; màn thấp quá (máy nhỏ, chữ lớn) thì cuộn trong thẻ thay vì tràn.
    private var card: some View {
        ViewThatFits(in: .vertical) {
            cardContent
            ScrollView { cardContent }
                .scrollBounceBehavior(.basedOnSize)
        }
        .background { DrawerGlassSheetBackground() }
        .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
        .environment(\.colorScheme, .dark)
        // Chạm trong thẻ không rơi xuống lớp tối bên dưới.
        .contentShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
        .onTapGesture {}
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Hẹn giờ tắt")
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            SleepTimerOptionsView(
                selectedMinutes: selectedPresetMinutes,
                endOfItemTitle: "Hết chương",
                endOfItemIcon: "bookmark.fill",
                isEndOfItemSelected: ttsState.snapshot.timerMode == .endOfChapter,
                customMinutes: $customMinutes,
                onSelectMinutes: { minutes in
                    TTSManager.shared.startSleepTimer(minutes: minutes)
                    onClose()
                },
                onSelectEndOfItem: {
                    TTSManager.shared.setStopAtEndOfChapter()
                    onClose()
                },
                scrolls: false,
                chapterCounts: TTSManager.sleepTimerChapterPresets,
                selectedChapterCount: selectedChapterCount,
                onSelectChapterCount: { count in
                    TTSManager.shared.setStopAfterChapters(count)
                    onClose()
                }
            )
        }
        .padding(16)
    }

    // MARK: - Header nhỏ

    /// Một hàng cao cố định 32: chữ đổi tại chỗ theo trạng thái, không chèn / bớt hàng.
    private var header: some View {
        let mode = ttsState.snapshot.timerMode
        let isOn = mode != .off
        return HStack(spacing: 8) {
            Image(systemName: "timer")
                .font(.system(size: 15, weight: .semibold))
            Text(headerTitle(for: mode))
                .font(.system(size: 15, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            if isOn {
                cancelButton
            } else {
                Text("Chưa hẹn")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .foregroundStyle(isOn ? Color.accentColor : Color.primary)
        .frame(height: Self.headerHeight)
        .padding(.horizontal, 4)
    }

    private func headerTitle(for mode: TTSManager.SleepTimerMode) -> String {
        switch mode {
        case .off:
            return "Hẹn giờ tắt"
        case .endOfChapter:
            return "Dừng khi hết chương"
        case .chapters(let total, let remaining):
            // `remaining` tính cả chương đang nghe.
            return "Dừng sau \(total) chương · còn \(remaining)"
        case .minutes(let minutes):
            // Badge rỗng lúc bộ đếm chưa chạy (vừa hẹn, chưa tới nhịp đầu) ⇒ ghi tròn số phút đã hẹn.
            let badge = ttsState.snapshot.sleepTimerBadgeText
            return "Còn " + (badge.isEmpty ? "\(minutes):00" : badge)
        }
    }

    /// Cùng kiểu viên "Hủy" cạnh ⏱ của sheet nghe mini, nhưng khung cao bằng header (không `minHeight` 44 ⇒ header không
    /// phình).
    private var cancelButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                TTSManager.shared.cancelSleepTimer()
            }
        } label: {
            Text("Hủy")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.red)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.red.opacity(0.12)))
                .frame(height: Self.headerHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Hủy hẹn giờ tắt")
    }

    private var selectedPresetMinutes: Int? {
        if case .minutes(let minutes) = ttsState.snapshot.timerMode { return minutes }
        return nil
    }

    private var selectedChapterCount: Int? {
        if case .chapters(let total, _) = ttsState.snapshot.timerMode { return total }
        return nil
    }
}

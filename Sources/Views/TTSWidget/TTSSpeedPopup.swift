import SwiftUI
import UIKit

/// Popup **Tốc độ phát** của TTS giữa màn (2026-12-05, anh Bửu: "mockup thêm 1 nút tốc độ, bấm vào hiển thị popup điều
/// chỉnh tốc độ phát" — duyệt mockup https://claude.ai/artifact/SLcxm7nvLcm8XQ5JktKdzX, bảng "Sheet nghe"). Mở bằng nút
/// "Tốc độ" của sheet nghe mini qua `.ttsSpeedPopup(isPresented:)` (`TTSSpeedPopupModifier`) — đừng dựng view này trực tiếp.
///
/// - Dáng `TTSSleepTimerPopup`: lớp tối 45% phủ cả màn (chạm ⇒ đóng), thẻ kính rộng tối đa 360 bo 16, hiện mờ dần + phóng nhẹ.
/// - Header cao cố định 32: "Tốc độ phát" + "?" (`SectionHelpButton`); bên phải viên "Về 1,0×" khi đang khác 1,0, chữ mờ
///   "Mặc định" khi đang 1,0 — đổi chữ tại chỗ, không chèn hàng.
/// - Khối số lớn (dáng khối tuỳ chỉnh của `SleepTimerOptionsView`): −/+ bước 0,1 và thanh trượt theo
///   `TTSSpeedPolicy.playbackRange` — cùng dải, cùng bước với "Tốc độ" ở Cài đặt TTS.
/// - "Mức nhanh": 6 mức; chọn mức **không** đóng popup (nghe thử rồi chỉnh tiếp). Chỉ chạm ngoài thẻ mới đóng.
/// - Ghi thẳng `TTSManager.shared.speed` — **cùng biến** Cài đặt TTS chỉnh, nên đổi ở đây là đổi ở đó; trình phát kéo tốc
///   độ ngay, **không** tạm dừng như Cài đặt TTS. Đóng popup ⇒ `liveSpeedChangeDidFinish(from:)` một lần (vtts tự đọc nhanh
///   đổi tốc độ tự đọc ⇒ nạp lại phần đệm — `TTSManager+LiveSpeed`). Giá trị đang kéo giữ ở `@State` cục bộ (đọc một lần lúc
///   mở): popup phủ cả màn nên không chỗ nào khác đổi tốc độ khi nó đang mở, còn đọc ngược từ snapshot (trễ một nhịp run
///   loop) thì thanh trượt giật về số cũ giữa lúc kéo.
struct TTSSpeedPopup: View {
    /// Đóng popup (chỗ trình bày đóng `fullScreenCover`, không hiệu ứng trượt).
    let onClose: () -> Void

    /// Engine dự phòng của đoạn đang phát lúc mở popup — có thì popup chỉnh tốc độ
    /// dự phòng của engine đó thay vì tốc độ trình đọc chính (1.3.1389).
    private let fallbackEngine: TTSOnlineFallbackSettings.Engine? =
        TTSManager.shared.currentFallbackEngine
    @State private var speed: Double = TTSSpeedPolicy.clampPlayback(
        TTSManager.shared.currentFallbackEngine.map {
            TTSOnlineFallbackSettings.playbackSpeed(for: $0)
        } ?? TTSManager.shared.speed
    )
    /// Tốc độ lúc mở popup — so lúc đóng (`liveSpeedChangeDidFinish`).
    @State private var openingSpeed: Double = TTSManager.shared.currentFallbackEngine.map {
        TTSOnlineFallbackSettings.playbackSpeed(for: $0)
    } ?? TTSManager.shared.speed
    @State private var appeared = false

    /// Các mức của hàng "Mức nhanh" (mockup duyệt 2026-12-05).
    static let presets: [Double] = [0.8, 1.0, 1.2, 1.5, 2.0, 3.0]
    private static let step = 0.1
    private static let cardMaxWidth: CGFloat = 360
    private static let headerHeight: CGFloat = 32
    private static let cornerRadius: CGFloat = 16

    /// "1,2×" — số tốc độ trên nút "Tốc độ" của sheet nghe và trong popup (dấu phẩy thập phân như mockup Cài đặt TTS).
    static func label(_ value: Double) -> String {
        String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",") + "×"
    }

    var body: some View {
        ZStack {
            Color.black
                .opacity(appeared ? 0.45 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: onClose)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("Đóng tốc độ phát")

            card
                .frame(maxWidth: Self.cardMaxWidth)
                .padding(.horizontal, 16)
                .padding(.vertical, 24)
                .scaleEffect(appeared ? 1 : 0.94)
                .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.18)) { appeared = true }
        }
        .onDisappear {
            if fallbackEngine == nil {
                TTSManager.shared.liveSpeedChangeDidFinish(from: openingSpeed)
            }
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
        .accessibilityLabel("Tốc độ phát")
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            valueBlock
            presetSection
        }
        .padding(16)
    }

    // MARK: - Header

    /// Một hàng cao cố định 32: bên phải đổi chữ tại chỗ theo tốc độ, không chèn / bớt hàng.
    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "gauge.with.dots.needle.67percent")
                .font(.system(size: 15, weight: .semibold))
            Text("Tốc độ phát")
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(1)
            if let fallbackEngine {
                Text("Dự phòng")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.orange)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.orange.opacity(0.18), in: Capsule())
                Text(fallbackEngine.title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.cyan)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.cyan.opacity(0.18), in: Capsule())
            }
            SectionHelpButton(
                accessibilityLabel: "Giải thích tốc độ phát",
                paragraphs: [
                    fallbackEngine == nil
                        ? "Cùng một giá trị với **Tốc độ** ở Cài đặt TTS — đổi ở đây là đổi ở đó."
                        : "Đoạn đang phát do giọng dự phòng đọc — popup này chỉnh **tốc độ dự phòng** của \(fallbackEngine?.title ?? ""), chung với màn Giọng dự phòng.",
                    "Đọc bằng file âm thanh (VieNeu, NghiTTS, vtts, ViPocket, VietTiny, DongLao, tiện ích) đổi ngay ở đoạn đang phát; Siri đổi từ đoạn kế tiếp.",
                    "VieNeu Nano: tốc độ nghe = tốc độ tổng hợp × tốc độ phát. Nhanh quá (Nano trên khoảng 2,7×, Turbo trên 2,0×) máy có thể đọc không kịp, hụt tiếng."
                ]
            )
            .frame(width: 30, height: Self.headerHeight)
            Spacer(minLength: 0)
            if isDefault {
                Text("Mặc định")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                resetButton
            }
        }
        .frame(height: Self.headerHeight)
        .padding(.horizontal, 4)
    }

    private var isDefault: Bool { abs(speed - 1) < 0.001 }

    private var resetButton: some View {
        Button {
            setSpeed(1)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 11, weight: .bold))
                Text("Về 1,0×")
                    .font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(Color.accentColor)
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background(Capsule().fill(Color.accentColor.opacity(0.15)))
            .frame(height: Self.headerHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Về tốc độ 1,0×")
    }

    // MARK: - Khối số lớn

    private var valueBlock: some View {
        VStack(spacing: 14) {
            HStack(spacing: 28) {
                stepButton(systemImage: "minus.circle.fill", label: "Chậm hơn 0,1×", isEnabled: canStepDown) {
                    setSpeed(speed - Self.step)
                }
                VStack(spacing: 2) {
                    Text(Self.label(speed))
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.primary)
                    Text("tốc độ phát")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(.secondary)
                }
                .frame(width: 96)
                stepButton(systemImage: "plus.circle.fill", label: "Nhanh hơn 0,1×", isEnabled: canStepUp) {
                    setSpeed(speed + Self.step)
                }
            }
            VStack(spacing: 4) {
                Slider(
                    value: Binding(get: { speed }, set: { setSpeed($0) }),
                    in: TTSSpeedPolicy.playbackRange,
                    step: Self.step
                )
                .accessibilityLabel("Tốc độ phát")
                .accessibilityValue(Self.label(speed))
                HStack {
                    Text(Self.label(TTSSpeedPolicy.playbackRange.lowerBound))
                    Spacer()
                    Text(Self.label(TTSSpeedPolicy.playbackRange.upperBound))
                }
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(uiColor: .secondarySystemGroupedBackground)))
    }

    private var canStepDown: Bool { speed > TTSSpeedPolicy.playbackRange.lowerBound + 0.001 }
    private var canStepUp: Bool { speed < TTSSpeedPolicy.playbackRange.upperBound - 0.001 }

    /// Cùng dáng nút −/+ của khối tuỳ chỉnh hẹn giờ (`SleepTimerOptionsView`): 26pt trắng; tới đầu dải thì mờ, tắt.
    private func stepButton(systemImage: String, label: String, isEnabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 26))
                .foregroundStyle(Color.white)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.3)
        .accessibilityLabel(label)
    }

    // MARK: - Mức nhanh

    private var presetSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Mức nhanh")
                .font(.footnote)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(Self.presets, id: \.self) { preset in
                    presetChip(preset)
                }
            }
        }
    }

    /// Chip theo kiểu ô mốc hẹn giờ (`SleepTimerOptionsView.presetButton`): đang chọn ⇒ chữ màu nhấn, nền nhấn mờ 18%, viền 60%.
    private func presetChip(_ preset: Double) -> some View {
        let isSelected = abs(speed - preset) < 0.001
        return Button {
            setSpeed(preset)
        } label: {
            Text(Self.label(preset))
                .font(.subheadline)
                .fontWeight(isSelected ? .bold : .medium)
                .monospacedDigit()
                .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(isSelected ? Color.accentColor.opacity(0.18) : Color(uiColor: .secondarySystemGroupedBackground))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(isSelected ? Color.accentColor.opacity(0.6) : Color.clear, lineWidth: 1)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Tốc độ \(Self.label(preset))")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Ghi

    /// Kẹp vào dải, làm tròn về bước 0,1 (`× 10` rồi `/ 10` ⇒ 1,2 chứ không 1,2000000000000002) rồi ghi
    /// `TTSManager.shared.speed` — `didSet` lưu khoá tốc độ của trình đọc + áp ngay cho trình phát (`updatePlaybackParams`).
    private func setSpeed(_ value: Double) {
        let rounded = (TTSSpeedPolicy.clampPlayback(value) * 10).rounded() / 10
        guard abs(rounded - speed) > 0.0001 else { return }
        UISelectionFeedbackGenerator().selectionChanged()
        speed = rounded
        if let fallbackEngine {
            TTSOnlineFallbackSettings.setPlaybackSpeed(rounded, for: fallbackEngine)
            TTSManager.shared.applyFallbackSpeedChange()
        } else {
            TTSManager.shared.speed = rounded
        }
    }
}

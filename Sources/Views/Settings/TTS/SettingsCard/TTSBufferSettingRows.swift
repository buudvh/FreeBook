import SwiftUI

/// Các hàng **bộ đệm & tải trước** của trình đọc đang chọn (Cài đặt TTS kiểu thẻ, 2026-12-05, mockup anh Bửu duyệt) — thay
/// Section 5 "Tải trước dữ liệu" cũ, giữ nguyên khoá, dải, bước của từng trình đọc:
/// - trình đọc có **một** thiết lập (Siri, vtts, tiện ích mà tự khai cả số đoạn lẫn độ dài) ⇒ hàng nằm thẳng trong mục
///   "Nâng cao" (`showsIcons`, ↺ ở tiêu đề mục);
/// - từ **hai** thiết lập ⇒ hàng "Bộ đệm & tải trước ›" sang trang con `TTSBufferSettingsView`.
///
/// `kinds(tool:preloadSize:maxLength:)` là **nguồn duy nhất** của danh sách theo trình đọc — đếm số hàng để chọn hai kiểu trên.
struct TTSBufferSettingRows: View {
    enum Kind: Hashable {
        /// Số đoạn tải trước — `vieneuPrefetchCount` (VieNeu) / `extPrefetchCount` (tiện ích chưa tự khai `preloadSize`).
        case prefetchCount
        /// Độ dài phân đoạn — `chunkLength` (khoá theo trình đọc). Có tác dụng thật với engine local:
        /// `TTSManager.playbackParagraphs` cắt đoạn bằng `NghiUtteranceSegmenter` theo giá trị này.
        case chunkLength
        /// Ngưỡng nạp bộ đệm (giây) — `vieneuSafeCachedTimeThreshold` / `nghittsSafeCachedTimeThreshold`.
        case cachedThreshold
        /// Dãn cách nạp trước (ms) — `prefetchDelayMs`, chỉ đường worker của TTS tiện ích (engine local không đọc giá trị này).
        case prefetchDelay
    }

    let kinds: [Kind]
    let showsIcons: Bool
    @ObservedObject private var ttsManager = TTSManager.shared

    init(kinds: [Kind], showsIcons: Bool = false) {
        self.kinds = kinds
        self.showsIcons = showsIcons
    }

    /// Danh sách hàng theo trình đọc — cùng nhánh với Section 5 cũ (vtts không có số đoạn tải trước: engine local nạp theo
    /// ngưỡng giây; ngưỡng đệm của nó dùng chung NghiTTS, không có hàng riêng).
    static func kinds(tool: String, preloadSize: Int?, maxLength: Int?) -> [Kind] {
        switch tool {
        case "vieneu":
            return [.prefetchCount, .chunkLength, .cachedThreshold]
        case "nghitts":
            return [.cachedThreshold, .chunkLength]
        case "system", TTSManager.VttsSettings.tool, SiriShortcutTTSSettings.tool:
            // Siri giọng hay: số đoạn nạp trước cố định (`SiriShortcutTTSSettings.prefetchCount`).
            return [.chunkLength]
        default:
            var result: [Kind] = []
            if preloadSize == nil { result.append(.prefetchCount) }
            if maxLength == nil { result.append(.chunkLength) }
            result.append(.prefetchDelay)
            return result
        }
    }

    /// Đoạn giải thích sau nút "?" — chữ của chú thích ngưỡng đệm cũ (VieNeu / NghiTTS), giờ nằm trong popover.
    static func helpParagraphs(kinds: [Kind], tool: String, thresholdSeconds: Int) -> [LocalizedStringKey] {
        guard kinds.contains(.cachedThreshold) else { return [] }
        if tool == "nghitts" {
            return ["**Ngưỡng nạp bộ đệm**: tự động tổng hợp thêm âm thanh khi thời lượng đệm âm thanh liên tục còn lại giảm xuống dưới \(thresholdSeconds) giây."]
        }
        return ["**Ngưỡng nạp bộ đệm**: nạp thêm khi đệm còn dưới \(thresholdSeconds) giây."]
    }

    var body: some View {
        ForEach(kinds, id: \.self) { kind in
            row(kind)
        }
    }

    @ViewBuilder
    private func row(_ kind: Kind) -> some View {
        switch kind {
        case .prefetchCount:
            let count = prefetchCount
            TTSSettingsStepperRow(
                "Số đoạn tải trước",
                icon: icon("square.stack.3d.up"),
                valueText: "\(count.wrappedValue) đoạn",
                value: count,
                range: 2...10
            )
        case .chunkLength:
            TTSSettingsStepperRow(
                "Độ dài phân đoạn",
                icon: icon("ruler"),
                valueText: "\(ttsManager.chunkLength) ký tự",
                value: $ttsManager.chunkLength,
                range: 50...500,
                step: 10
            )
        case .cachedThreshold:
            let seconds = cachedThreshold
            TTSSettingsStepperRow(
                "Ngưỡng nạp bộ đệm",
                icon: icon("hourglass"),
                valueText: "\(seconds.wrappedValue) giây",
                value: seconds,
                range: 4...20
            )
        case .prefetchDelay:
            TTSSettingsStepperRow(
                "Dãn cách nạp trước",
                icon: icon("timer"),
                valueText: "\(ttsManager.prefetchDelayMs) ms",
                value: $ttsManager.prefetchDelayMs,
                range: 300...5000,
                step: 50
            )
        }
    }

    private func icon(_ systemName: String) -> TTSSettingsIconLabel.Icon? {
        showsIcons ? .system(systemName) : nil
    }

    private var prefetchCount: Binding<Int> {
        ttsManager.tool == "vieneu" ? $ttsManager.vieneuPrefetchCount : $ttsManager.extPrefetchCount
    }

    /// Ngưỡng lưu bằng `Double` (bước 1 giây) qua setter riêng của từng engine.
    private var cachedThreshold: Binding<Int> {
        let manager = ttsManager
        let isVieNeu = manager.tool == "vieneu"
        return Binding(
            get: { Int(isVieNeu ? manager.vieneuSafeCachedTimeThreshold : manager.nghittsSafeCachedTimeThreshold) },
            set: { newValue in
                if isVieNeu {
                    manager.setVieNeuSafeCachedTimeThreshold(Double(newValue))
                } else {
                    manager.setNghiTTSSafeCachedTimeThreshold(Double(newValue))
                }
            }
        )
    }
}

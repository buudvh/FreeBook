import Combine
import SwiftUI

/// Phần **VieNeu-TTS** của màn Cài đặt TTS: hàng giọng đọc và thanh "Tốc độ tổng hợp" (Nano). Các hàng VieNeu của mục
/// "Phát âm" ở `TTSReaderPronunciationRows` (dùng chung với màn Giọng dự phòng — thêm công tắc VieNeu mới thì thêm ở đó),
/// lối vào Cài đặt VieNeu TTS ở mục "Nâng cao" (`TTSReaderSettingsLinkRow`), bộ đệm ở trang con `TTSBufferSettingsView`.
extension TTSSettingsView {
    /// Hàng giọng đọc của VieNeu (1.3.900): tóm tắt giọng đang đọc, bấm ⇒ sheet Giọng đọc offline gom
    /// (1.3.1397, gắn ở gốc `Form` qua `showingOfflineVoicePicker`). Không có hàng tải model riêng:
    /// mỗi giọng trong sheet có nút tải của nó.
    var vieNeuVoicePicker: some View {
        VieNeuVoiceSummaryRow { showingOfflineVoicePicker = true }
    }

    /// Đọc lại thiết lập VieNeu **thẳng từ `UserDefaults`** mỗi lần mở màn Cài đặt (lỗi 1.3.456: `@State` chỉ khởi
    /// tạo **một lần** lúc View dựng, nên mở lại màn từ tab Cài đặt thấy giá trị mặc định thay vì giá trị đã lưu).
    ///
    /// Từ 1.3.899 không còn "Tiết kiệm pin" / "Chế độ tạo audio" / "Số luồng tổng hợp" (Nano luôn Cân bằng + 2 luồng).
    func refreshVieNeuSettings() {
        // Tốc độ tổng hợp (1.3.465) — đọc thẳng `UserDefaults`, không qua service.
        vieNeuSynthesisSpeed = VieNeuSynthesisPolicy.synthesisSpeed(from: .standard)
        // Cờ từ điển tiếng Nhật + trạng thái "đã tải từ điển" đọc thẳng kho, cùng lý do.
        vieNeuJapaneseFlags.refresh()
        // Danh sách giọng + trạng thái tải của hàng giọng đọc / sheet chọn giọng (đọc đĩa ngoài main).
        if ttsManager.tool == "vieneu" { VieNeuVoiceDirectory.shared.reload() }
    }

    // MARK: - Tốc độ tổng hợp (1.3.465)

    /// Thanh **"Tốc độ tổng hợp"** của Nano ở mục Tốc độ — hàng dùng chung `VieNeuSynthesisSpeedRow` (cùng màn Giọng dự
    /// phòng). Dòng "Nghe thực tế X×" luôn có mặt dưới thanh, đổi cam khi tích hai thanh vượt 2,0×.
    var vieNeuSynthesisSpeedSliderRow: some View {
        VieNeuSynthesisSpeedRow(synthesisSpeed: $vieNeuSynthesisSpeed, playbackSpeed: ttsManager.speed) {
            // Phần đệm đã tổng hợp ở tốc độ cũ phải bị bỏ: đoạn đang phát được giữ nguyên, các đoạn sau nạp lại.
            ttsManager.invalidateVieNeuSynthesisSpeed()
        }
    }

    /// Đưa tốc độ tổng hợp về 1,0× — dùng cho ↺ của mục Tốc độ. Thanh tự lưu + bỏ phần đệm khi giá trị đổi.
    func resetVieNeuSynthesisSpeed() {
        // Turbo không có tốc độ tổng hợp (hàng bị ẩn) ⇒ đừng âm thầm đặt lại giá trị của Nano.
        guard ttsManager.tool == "vieneu", !isVieNeuTurboSelected else { return }
        vieNeuSynthesisSpeed = 1.0
    }
}

/// Trạng thái của phần **tiếng Nhật** cho VieNeu (công tắc "Tự động phiên âm tiếng Nhật" bỏ ở 1.3.899). Công tắc "Đọc tên
/// Nhật theo âm tiết" (1.3.950) từ 1.3.973 là hàng chung "Phiên âm tiếng Nhật" (`TTSJapaneseTransliterationRow`, tự giữ
/// trạng thái, lưu riêng từng trình đọc) nên không còn ở đây.
///
/// **Vì sao gom vào một `ObservableObject`** (thay vì `@AppStorage` ở `TTSSettingsView`): có từ lúc file chính sát trần
/// dòng của `check_architecture.py`; nay dùng chung với màn Giọng dự phòng (`TTSReaderPronunciationRows`).
///
/// **Vì sao `refresh()` đọc thẳng `UserDefaults`**: đây là bài học lỗi **1.3.456** — *"vào Cài đặt TTS từ
/// tab Cài đặt thì luôn hiển thị giá trị mặc định dù đã thay đổi cài đặt rồi"*: `@State` chỉ khởi tạo
/// **một lần** lúc View dựng, nên phải làm mới trong `.onAppear` (đi qua `refreshVieNeuSettings()`).
final class VieNeuJapaneseFlags: ObservableObject, @unchecked Sendable {
    /// "Áp dụng từ điển phiên âm VieNeu" — mặc định **BẬT** (1.3.1386, thiếu khoá = bật).
    @Published var dictionaryEnabled: Bool = true {
        didSet { UserDefaults.standard.set(dictionaryEnabled, forKey: VieNeuJapanesePreprocessor.dictionaryEnabledKey) }
    }

    /// "Đọc chậm đoạn có tên (Nano)" (1.3.952) — mặc định **Ít nhất 10%** (`VieNeuNameFrameBoost.defaultMode`).
    @Published var nameFrameBoost: VieNeuNameFrameBoost.Mode = VieNeuNameFrameBoost.defaultMode {
        didSet { VieNeuNameFrameBoost.mode = nameFrameBoost }
    }

    /// Đoạn giải thích sau nút "?" của mục "Phát âm" (Cài đặt TTS và màn Giọng dự phòng, `TTSReaderPronunciationRows`).
    static let nameFrameBoostHelp: LocalizedStringKey =
        "**Đọc chậm đoạn có tên (Nano)**: đoạn có tên phiên âm theo âm tiết (Gô Cu, Naruto…) được kéo dài tới 30% để không nuốt chữ. **Miễn phí** chỉ dùng phần máy vốn đã tính sẵn, không tốn thêm pin. **Ít nhất 10%** kéo dài thêm cả những đoạn không còn phần miễn phí, tốn thêm chút ít."

    /// Từ điển đã có dưới máy chưa — quyết định hiện lối vào hay hiện cảnh báo + nút tải.
    @Published var dictionaryDownloaded: Bool = false

    func refresh() {
        let defaults = UserDefaults.standard
        dictionaryEnabled = defaults.object(forKey: VieNeuJapanesePreprocessor.dictionaryEnabledKey) as? Bool ?? true
        nameFrameBoost = VieNeuNameFrameBoost.mode
        dictionaryDownloaded = VieNeuJapaneseDictionary.existsOnDisk()
    }
}

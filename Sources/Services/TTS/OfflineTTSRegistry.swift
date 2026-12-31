import Foundation

/// **Sổ đăng ký trình đọc offline** (1.3.1390, anh Bửu: "ext tts thêm ext nó tự thêm
/// option thêm giọng, em nên sửa offline lại như vậy đi") — một nguồn sự thật cho mọi
/// chỗ liệt kê trình offline: menu Trình đọc, giọng dự phòng, chia sẻ từ điển phiên
/// âm giữa các TTS. Thêm trình offline mới = thêm một `Descriptor` ở đây (kèm engine +
/// danh sách giọng của nó) thì tuỳ chọn giọng/từ điển/dự phòng tự xuất hiện theo,
/// không khai báo tay từng màn như trước.
enum OfflineTTSRegistry {
    struct Descriptor: Identifiable, Sendable {
        /// `TTSManager.tool` của trình đọc.
        let tool: String
        /// Nhãn đầy đủ trong menu Trình đọc / giọng dự phòng.
        let menuTitle: String
        /// Chữ cuối hàng "Trình đọc".
        let rowTitle: String
        /// Tên ngắn (tiêu đề mục, badge).
        let shortName: String
        /// Trình có tuỳ chọn thêm giọng (clone / nhập giọng) trong sheet Giọng đọc.
        let supportsAddVoice: Bool

        var id: String { tool }
    }

    static let all: [Descriptor] = [
        Descriptor(
            tool: "nghitts", menuTitle: "NghiTTS (Piper Offline)",
            rowTitle: "NghiTTS (Piper) · Offline", shortName: "NghiTTS",
            supportsAddVoice: false
        ),
        Descriptor(
            tool: "vieneu", menuTitle: "VieNeu-TTS v3 (Offline)",
            rowTitle: "VieNeu-TTS v3 · Offline", shortName: "VieNeu",
            supportsAddVoice: true
        ),
        Descriptor(
            tool: TTSManager.VttsSettings.tool, menuTitle: "vtts Việt–Anh (Offline)",
            rowTitle: "vtts Việt–Anh · Offline", shortName: "vtts",
            supportsAddVoice: true
        ),
        Descriptor(
            tool: TTSManager.ViPocketSettings.tool, menuTitle: "ViPocket Việt–Anh (Offline)",
            rowTitle: "ViPocket Việt–Anh · Offline", shortName: "ViPocket",
            supportsAddVoice: false
        ),
        Descriptor(
            tool: TTSManager.VietTinySettings.tool, menuTitle: "VietTiny Việt–Anh (Offline)",
            rowTitle: "VietTiny Việt–Anh · Offline", shortName: "VietTiny",
            supportsAddVoice: false
        ),
        Descriptor(
            tool: TTSManager.DongLaoSettings.tool, menuTitle: "DongLao Việt–Anh (Offline)",
            rowTitle: "DongLao Việt–Anh · Offline", shortName: "DongLao",
            supportsAddVoice: true
        )
    ]

    static func descriptor(tool: String) -> Descriptor? {
        all.first { $0.tool == tool }
    }
}

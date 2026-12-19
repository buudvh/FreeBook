import Foundation

/// **Sổ đăng ký trình đọc offline** (1.3.1390, anh Bửu: "ext tts thêm ext nó tự thêm
/// option thêm giọng, em nên sửa offline lại như vậy đi") — một nguồn sự thật cho mọi
/// chỗ liệt kê trình offline: menu Trình đọc, giọng dự phòng, chia sẻ từ điển phiên
/// âm giữa các TTS. Thêm trình offline mới = thêm một `Descriptor` ở đây (kèm engine +
/// danh sách giọng của nó) thì tuỳ chọn giọng/từ điển/dự phòng tự xuất hiện theo,
/// không khai báo tay từng màn như trước.
///
/// 1.3.1397: mỗi trình khai thêm `pickerKinds` (loại + cỡ model) cho sheet Giọng đọc
/// offline gom — menu lọc "Loại" / "Cỡ" dựng từ đây nên trình/giọng mới tự xuất hiện
/// trong bộ lọc. VieNeu một trình đọc nhưng hai loại lọc (Nano / Turbo, model đi theo
/// giọng) nên tách hai `PickerKind` cùng `tool`.
enum OfflineTTSRegistry {
    /// Mức cỡ model cho menu lọc "Cỡ" của sheet gom (anh Bửu chốt ngưỡng 19/12/2026).
    enum SizeClass: String, CaseIterable, Identifiable, Sendable {
        /// Model đóng sẵn trong app, không tải.
        case bundled
        /// Nhẹ: dưới 100 MB.
        case light
        /// Vừa: 100–250 MB.
        case medium
        /// Nặng: trên 250 MB.
        case heavy

        var id: String { rawValue }

        /// Chữ ngắn sau "Cỡ:" khi mức này đang được chọn.
        var shortTitle: String {
            switch self {
            case .bundled: return "Có sẵn"
            case .light: return "Nhẹ"
            case .medium: return "Vừa"
            case .heavy: return "Nặng"
            }
        }

        /// Nhãn đầy đủ trong menu xổ xuống.
        var menuTitle: String {
            switch self {
            case .bundled: return "Có sẵn trong app"
            case .light: return "Nhẹ (<100 MB)"
            case .medium: return "Vừa (100–250 MB)"
            case .heavy: return "Nặng (>250 MB)"
            }
        }
    }

    /// Một loại model trong sheet gom: đơn vị lọc "Loại" + cỡ thật của nó.
    struct PickerKind: Identifiable, Hashable, Sendable {
        /// Khoá loại (duy nhất trong sheet gom; VieNeu tách `vieneu-nano` / `vieneu-turbo`).
        let id: String
        /// `TTSManager.tool` của trình đọc chứa loại này.
        let tool: String
        /// Nhãn trong menu lọc "Loại" (Nghi / Nano / Turbo / vtts / ViPocket / DongLao).
        let title: String
        /// Tiền tố tiêu đề mục trong sheet gom để phân biệt giọng của trình nào.
        let sectionPrefix: String
        /// Cỡ model thật (MB, làm tròn); `nil` = đóng sẵn trong app.
        let sizeMB: Int?
        /// Mức cỡ suy từ `sizeMB` theo ngưỡng lọc.
        let sizeClass: SizeClass
    }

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
        /// Các loại model của trình trong sheet gom (thường một; VieNeu hai: Nano + Turbo).
        let pickerKinds: [PickerKind]

        var id: String { tool }
    }

    static let all: [Descriptor] = [
        Descriptor(
            tool: "nghitts", menuTitle: "NghiTTS (Piper Offline)",
            rowTitle: "NghiTTS (Piper) · Offline", shortName: "NghiTTS",
            supportsAddVoice: false,
            pickerKinds: [
                PickerKind(
                    id: "nghitts", tool: "nghitts", title: "Nghi", sectionPrefix: "NghiTTS",
                    sizeMB: 61, sizeClass: .light
                )
            ]
        ),
        Descriptor(
            tool: "vieneu", menuTitle: "VieNeu-TTS v3 (Offline)",
            rowTitle: "VieNeu-TTS v3 · Offline", shortName: "VieNeu",
            supportsAddVoice: true,
            pickerKinds: [
                PickerKind(
                    id: "vieneu-nano", tool: "vieneu", title: "Nano", sectionPrefix: "VieNeu Nano",
                    sizeMB: 347, sizeClass: .heavy
                ),
                PickerKind(
                    id: "vieneu-turbo", tool: "vieneu", title: "Turbo", sectionPrefix: "VieNeu Turbo",
                    sizeMB: 188, sizeClass: .medium
                )
            ]
        ),
        Descriptor(
            tool: TTSManager.VttsSettings.tool, menuTitle: "vtts Việt–Anh (Offline)",
            rowTitle: "vtts Việt–Anh · Offline", shortName: "vtts",
            supportsAddVoice: true,
            pickerKinds: [
                PickerKind(
                    id: TTSManager.VttsSettings.tool, tool: TTSManager.VttsSettings.tool,
                    title: "vtts", sectionPrefix: "vtts",
                    sizeMB: nil, sizeClass: .bundled
                )
            ]
        ),
        Descriptor(
            tool: TTSManager.ViPocketSettings.tool, menuTitle: "ViPocket Việt–Anh (Offline)",
            rowTitle: "ViPocket Việt–Anh · Offline", shortName: "ViPocket",
            supportsAddVoice: false,
            pickerKinds: [
                PickerKind(
                    id: TTSManager.ViPocketSettings.tool, tool: TTSManager.ViPocketSettings.tool,
                    title: "ViPocket", sectionPrefix: "ViPocket",
                    sizeMB: 42, sizeClass: .light
                )
            ]
        ),
        Descriptor(
            tool: TTSManager.DongLaoSettings.tool, menuTitle: "DongLao Việt–Anh (Offline)",
            rowTitle: "DongLao Việt–Anh · Offline", shortName: "DongLao",
            supportsAddVoice: true,
            pickerKinds: [
                PickerKind(
                    id: TTSManager.DongLaoSettings.tool, tool: TTSManager.DongLaoSettings.tool,
                    title: "DongLao", sectionPrefix: "DongLao",
                    sizeMB: 63, sizeClass: .light
                )
            ]
        )
    ]

    /// Mọi loại model của mọi trình offline, theo thứ tự đăng ký — nguồn của menu lọc "Loại".
    static var pickerKinds: [PickerKind] { all.flatMap(\.pickerKinds) }

    static func descriptor(tool: String) -> Descriptor? {
        all.first { $0.tool == tool }
    }
}

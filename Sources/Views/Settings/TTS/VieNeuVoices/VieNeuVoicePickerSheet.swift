import SwiftUI

/// **Sheet chọn giọng VieNeu** (1.3.900, mockup anh Bửu duyệt): chip "Nano | Turbo" (mở ra chọn sẵn model đang dùng),
/// rồi "Giọng của tôi" (giọng nhân bản của model đó), rồi Turbo "Tuyển chọn" + "Giọng khác" / Nano "Giọng có sẵn".
/// Các mục giọng nằm ở `VieNeuVoicePickerSections` (1.3.1397 tách ra để sheet Giọng đọc offline gom nhúng cùng
/// khối Nano / Turbo); vỏ này giữ chip, ô tìm, tiêu đề và vòng đời câu thử giọng.
///
/// - Không có dòng tải model riêng: mỗi giọng có nút ⬇ của nó. Nano tải chung một gói ⇒ bấm ⬇ một giọng Nano thì **mọi**
///   hàng Nano cùng hiện tiến độ; Turbo tải model nếu thiếu rồi file của đúng giọng đó ⇒ tiến độ chỉ ở hàng đó.
/// - Chọn giọng = `TTSManager.selectVieNeuVoice` ⇒ model đi theo giọng (khác model thì trình đọc nạp lại engine).
/// - Thử giọng qua `VieNeuVoicePreviewPlayer`; sheet đóng thì dừng câu thử.
/// - Xoá giọng theo chuẩn chung (1.3.1395): giọng nhân bản + Turbo tải về đã có file ⇒ 🗑 cuối hàng + nhấn giữ
///   "Xoá giọng" (nhân bản kèm Đổi tên; Turbo xoá file riêng giọng, model giữ lại); Nano có sẵn chung gói / chưa tải /
///   đang tải ⇒ mục xoá khoá kèm lý do. Xoá cả gói Nano / Turbo ở trang Cài đặt VieNeu TTS ("Xoá tất cả dữ liệu …").
/// - Ô tìm theo tên giọng (`VoiceNameSearch`: bỏ dấu, "đ" = "d") lọc trong chip đang chọn; đang tìm thì ẩn hàng
///   "Nhân bản giọng đọc", nhóm không còn giọng nào khớp thì ẩn cả nhóm.
/// - Hàng đầu "Nhân bản giọng đọc" ⇒ `VieNeuVoiceCloneSheet` (1.3.901).
/// - Nhân bản chéo (1.3.937, `VieNeuVoiceCopyRunner`): nhấn giữ giọng chưa có bản ở model kia ⇒ "Tạo bản Turbo / Nano"
///   (`VieNeuVoiceRowMenu`); giọng tự tạo chưa có bản ở model kia hiện trong "Giọng của tôi" của chip đích với nút
///   (`VieNeuVoiceCopyRow`). Không có mẫu gốc ⇒ hỏi trước (tạo từ tiếng máy đọc). Bắt đầu ⇒ sheet sang chip đích; lượt
///   của giọng có sẵn hiện tạm một hàng tiến độ ở đó. Kết quả báo bằng toast từ runner.
struct VieNeuVoicePickerSheet: View {
    static let helpText: [LocalizedStringKey] = [
        "Nhẹ: Nano, khoảng 29 CPU-giây mỗi 1.000 ký tự. Vừa: Turbo, 37–43 (đo Minh Quân Pro, Mai Anh). Nặng: Turbo có mẫu dài, ước tính. Đo trên iPhone 11.",
        "Tạo bản Nano / Turbo: nhấn giữ một giọng chưa có bản ở model kia. Có mẫu gốc thì nhân bản từ mẫu; không có thì app cho giọng đó đọc một đoạn khoảng 15 giây rồi nhân bản từ tiếng máy đọc, nên có thể kém giống hơn. Bản mới được ghép cặp cho chế độ đọc lai Nano · Turbo."
    ]

    @State private var model: VieNeuModelChoice = VieNeuModelChoice.current
    @State private var query = ""
    /// Giọng dự phòng (1.3.945): chọn = chỉ lưu lựa chọn, không chuyển trình đọc chính; không có hàng nhân bản.
    let selectsForFallback: Bool

    init(selectsForFallback: Bool = false) { self.selectsForFallback = selectsForFallback }

    private var directory: VieNeuVoiceDirectory { .shared }
    private var preview: VieNeuVoicePreviewPlayer { .shared }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VieNeuChipBar(options: [(value: VieNeuModelChoice.nano, title: "Nano"), (value: .turbo, title: "Turbo")], selection: $model)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                List {
                    Group {
                        VieNeuVoicePickerSections(
                            model: model,
                            query: query,
                            selectsForFallback: selectsForFallback,
                            onCopyLaunched: { model = $0 },
                            onCloneDismissed: { model = VieNeuModelChoice.current }
                        )
                    }
                    .glassSheetRows()
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Tìm theo tên giọng")
            .pageTitle("Giọng đọc", help: Self.helpText)
        }
        .onAppear {
            directory.reload()
            VieNeuCoreMLAccelerator.shared.refresh()
        }
        .onDisappear { preview.finishSession() }
        .onChange(of: preview.failureToken) { _, _ in
            ToastManager.shared.show(message: preview.failureMessage, type: .error)
        }
    }
}

extension View {
    /// Trình bày sheet chọn giọng VieNeu (kính, vuốt xuống đóng) — Cài đặt TTS gắn ở gốc `Form`.
    func vieNeuVoicePickerSheet(isPresented: Binding<Bool>, selectsForFallback: Bool = false) -> some View {
        sheet(isPresented: isPresented) {
            Group {
                VieNeuVoicePickerSheet(selectsForFallback: selectsForFallback)
                    .presentationDragIndicator(.visible)
            }
            .appGlassSheet()
        }
    }
}

import SwiftUI

/// **Chuẩn xoá giọng dùng chung mọi trình** (1.3.1395, anh Bửu báo nút xoá đang lệch nhau):
/// giọng xoá được có **cả** nút 🗑 cuối hàng **lẫn** nhấn giữ "Xoá giọng"; giọng không xoá
/// được (chưa tải, đóng sẵn trong app, Siri, tiện ích online, preset Nano chung gói) nhấn giữ
/// vẫn hiện mục xoá bị khoá kèm lý do ngắn thay vì mất nút lặng lẽ; đang tải liên quan thì
/// khoá cả 🗑 lẫn nhấn giữ. Một khuôn xác nhận (`ttsVoiceDeleteConfirmation`): tiêu đề
/// Xoá giọng “X”?, nút Xoá giọng / Huỷ, câu phụ nói xoá gì / giữ gì / lấy lại thế nào; một
/// khuôn toast (`toastDeleted` / `toastDeleteFailed`), dấu nháy “ ” thống nhất.
struct TTSVoiceDeleteButton: View {
    /// Trạng thái xoá của một hàng giọng — danh sách tính sẵn và truyền vào hàng + menu.
    enum State {
        /// Không hiện 🗑 cuối hàng (nhấn giữ vẫn có mục khoá nếu danh sách gắn menu).
        case hidden
        /// Xoá được: 🗑 đỏ cuối hàng + nhấn giữ "Xoá giọng" (hỏi lại ở danh sách).
        case enabled(() -> Void)
        /// Không xoá được lúc này: nhấn giữ mục xoá khoá kèm lý do ngắn. `showsButton` =
        /// giọng thuộc diện xoá được nhưng đang khoá (đang tải / chưa tải) ⇒ 🗑 mờ cuối hàng;
        /// giọng không bao giờ xoá được (Siri, tiện ích, đóng sẵn, Nano chung gói) ⇒ không 🗑.
        case locked(reason: String, showsButton: Bool = true)
    }

    let voiceName: String
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "trash")
                .font(.system(size: 15, weight: .semibold))
                // `.red` literal có chủ ý: hành động xoá, không theo màu nhấn.
                .foregroundColor(isEnabled ? .red : .secondary)
                .frame(width: 28, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(!isEnabled)
        .accessibilityLabel("Xoá giọng \(voiceName)")
    }

    /// 🗑 cuối hàng theo `State` — hàng giọng (`TTSVoiceListRow`, `VieNeuVoiceListRow`) dùng.
    struct Trailing: View {
        let state: State
        let voiceName: String

        var body: some View {
            switch state {
            case .hidden:
                EmptyView()
            case .enabled(let action):
                TTSVoiceDeleteButton(voiceName: voiceName, action: action)
            case .locked(_, let showsButton):
                if showsButton {
                    TTSVoiceDeleteButton(voiceName: voiceName, isEnabled: false, action: {})
                }
            }
        }
    }

    /// Mục "Xoá giọng" trong menu nhấn giữ theo `State`.
    struct MenuItem: View {
        let state: State

        var body: some View {
            switch state {
            case .hidden:
                EmptyView()
            case .enabled(let action):
                Button(role: .destructive, action: action) {
                    Label("Xoá giọng", systemImage: "trash")
                }
            case .locked(let reason, _):
                Button {} label: {
                    Label("Xoá giọng — \(reason)", systemImage: "trash")
                }
                .disabled(true)
            }
        }
    }

    static func toastDeleted(_ voiceName: String) {
        ToastManager.shared.show(message: "Đã xoá giọng “\(voiceName)”.", type: .success)
    }

    static func toastDeleteFailed(_ voiceName: String, _ error: Error) {
        ToastManager.shared.show(
            message: "Lỗi xoá giọng “\(voiceName)”: \(error.localizedDescription)", type: .error
        )
    }
}

extension View {
    /// Hộp xác nhận xoá một giọng — khuôn chung mọi trình (xem `TTSVoiceDeleteButton`).
    func ttsVoiceDeleteConfirmation(
        name: String,
        isPresented: Binding<Bool>,
        message: String,
        onDelete: @escaping () -> Void
    ) -> some View {
        confirmationDialog(
            "Xoá giọng “\(name)”?",
            isPresented: isPresented,
            titleVisibility: .visible
        ) {
            Button("Xoá giọng", role: .destructive, action: onDelete)
            Button("Huỷ", role: .cancel) {}
        } message: {
            Text(message)
        }
    }
}

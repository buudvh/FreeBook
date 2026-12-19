import SwiftUI

/// Menu **nhấn giữ** của một hàng ở sheet chọn giọng VieNeu: "Tạo bản Turbo" / "Tạo bản Nano"
/// (1.3.937) khi giọng chưa có bản ở model kia (`VieNeuVoiceDirectory.copySource(for:)`), Đổi
/// tên cho giọng nhân bản, và mục "Xoá giọng" theo chuẩn chung (1.3.1395 — clone và Turbo tải
/// về xoá được kèm 🗑 cuối hàng; Nano có sẵn chung gói / chưa tải / đang tải thì mục xoá khoá
/// kèm lý do).
struct VieNeuVoiceRowMenu: ViewModifier {
    let entry: VieNeuVoiceEntry
    let copySource: VieNeuVoiceCopySource?
    /// Giọng nguồn đã tải đủ và không có lượt tạo nào đang chạy.
    let canCopy: Bool
    let deleteState: TTSVoiceDeleteButton.State
    let onCopy: (VieNeuVoiceCopySource) -> Void
    let onRename: () -> Void

    func body(content: Content) -> some View {
        content.contextMenu {
            if let copySource {
                Button {
                    onCopy(copySource)
                } label: {
                    Label("Tạo bản \(copySource.target.label)", systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(!canCopy)
            }
            if entry.isMine {
                Button(action: onRename) {
                    Label("Đổi tên", systemImage: "pencil")
                }
            }
            TTSVoiceDeleteButton.MenuItem(state: deleteState)
        }
    }
}

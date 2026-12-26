import SwiftUI

/// Nút "Load từ API": lấy danh sách model của provider rồi mở bảng tick chọn. **Không** ghi đè danh sách đang có — thứ tự
/// tự xếp và model đã xoá được giữ nguyên.
struct AIModelLoadButton: View {
    @Binding var list: AIModelList
    let load: () async throws -> [String]

    @State private var isLoading = false
    @Environment(\.aiModelPickerPresenter) private var pickerPresenter

    var body: some View {
        Button(action: start) {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "arrow.down.to.line")
                }
                Text("Load từ API")
            }
        }
        .disabled(isLoading)
    }

    private func start() {
        isLoading = true
        Task {
            defer { isLoading = false }
            do {
                let models = try await load()
                guard !models.isEmpty else {
                    ToastManager.shared.show(message: "API không trả về model nào.", type: .error)
                    return
                }
                list.recordLoaded(models)
                let listBinding = $list
                guard let pickerPresenter else {
                    AppLogger.shared.log("❌ [AIModels] Trang này chưa gắn aiModelPickerHost, không mở được bảng chọn model")
                    return
                }
                pickerPresenter.present(AIModelPickerHost.Request(
                    fetched: models,
                    existing: listBinding.wrappedValue.models,
                    onAdd: { listBinding.wrappedValue.append($0) }
                ))
            } catch {
                ToastManager.shared.show(message: "Lỗi load model: \(error.localizedDescription)", type: .error)
            }
        }
    }
}

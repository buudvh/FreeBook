import SwiftUI

/// Dòng báo đầu khung chat khi model của đoạn chat cũ không còn trong danh sách của provider: app đã chuyển sang model
/// đang chọn, kèm menu chọn model khác.
struct ReaderAIMissingModelBanner: View {
    let missingModel: String
    @Binding var selectedModel: String
    let availableModels: [String]
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(message)
                .font(.footnote)
                .foregroundColor(.primary)
            if !availableModels.isEmpty {
                Menu {
                    ForEach(availableModels, id: \.self) { model in
                        Button(model) {
                            selectedModel = model
                            onDismiss()
                        }
                    }
                } label: {
                    Text("Chọn model khác")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.purple)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.12))
    }

    private var message: String {
        let gone = "Đoạn chat này dùng model cũ \(missingModel), không còn trong danh sách."
        return selectedModel.isEmpty
            ? "\(gone) Provider này chưa có model nào, vào Cài đặt AI để load."
            : "\(gone) App đã chuyển sang \(selectedModel)."
    }
}

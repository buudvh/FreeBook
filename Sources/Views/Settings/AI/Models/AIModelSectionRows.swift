import SwiftUI

/// Ba hàng của mục "Model" (anh Bửu duyệt mockup https://claude.ai/artifact/U9viMyBdByhESrX6iEvsWL khung 1): model đang
/// chọn, lối vào trang danh sách model, "Load từ API". Dùng chung cho "Sửa profile" và sheet thêm provider.
struct AIModelSectionRows: View {
    @Binding var list: AIModelList
    let providerName: String
    let isLoadDisabled: Bool
    let load: () async throws -> [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Đang chọn")
            Text(list.selected.isEmpty ? "Chưa có model" : list.selected)
                .font(.footnote)
                .foregroundColor(list.selected.isEmpty ? .orange : .secondary)
                .lineLimit(1)
        }

        NavigationLink {
            AIModelListView(list: $list, providerName: providerName, isLoadDisabled: isLoadDisabled, load: load)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text("Danh sách model")
                Text("\(list.models.count) model, tự xếp thứ tự")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }

        AIModelLoadButton(list: $list, load: load)
            .disabled(isLoadDisabled)
    }
}

import SwiftUI
import SwiftData

/// Chọn bộ sưu tập cho một truyện — hiện ra ngay sau khi thêm truyện vào kệ. **Được phép bỏ trống**:
/// truyện trên kệ không nhất thiết thuộc bộ nào.
///
/// Không cần nạp `Book`: một bộ có chứa truyện hay không đọc được từ `collection.books`.
///
/// **Sheet đo trước** (1.3.1196, đợt 2 "hết giật sheet"): mọi chỗ mở dùng `.glassPremeasuredSheet(…, key: "Chọn bộ sưu tập")`
/// và truyền `.modelContext(...)` (sheet là `UIHostingController` riêng, không thừa hưởng environment) ⇒ thân là `VStack` các ô,
/// tiêu đề + "Xong" ở `GlassSheetTitleBar`, đóng bằng `close()`.
struct CollectionPickerSheet: View {
    let bookId: String
    var title: String = "Thêm vào bộ sưu tập"

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.premeasuredSheetActions) private var sheetActions

    @Query(sort: [SortDescriptor(\BookCollection.sortOrder), SortDescriptor(\BookCollection.createdAt)])
    private var collections: [BookCollection]

    @State private var selected: Set<String> = []
    @State private var didPreload = false
    @State private var showingCreateAlert = false
    @State private var newName = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassSheetTitleBar(title) {
                Button("Xong") { commit() }
                    .headerTextButton()
            }
            if collections.isEmpty {
                Text("Chưa có bộ sưu tập nào. Tạo một bộ để nhóm các truyện theo ý bạn.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .glassSheetCell()
            } else {
                GlassSheetSection {
                    ForEach(collections) { collection in
                        collectionRow(collection)
                    }
                } header: {
                    SectionHelpHeader("Bộ sưu tập", paragraphs: ["Bỏ trống cũng được — truyện vẫn nằm trên kệ sách."])
                }
            }
            Button {
                newName = ""
                showingCreateAlert = true
            } label: {
                Label("Tạo bộ sưu tập mới", systemImage: "folder.badge.plus")
                    .foregroundColor(.accentColor)
                    .glassSheetCell()
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.top, 14)
        .padding(.bottom, 16)
        .onAppear(perform: preloadSelection)
        .alert("Bộ sưu tập mới", isPresented: $showingCreateAlert) {
            TextField("Tên bộ sưu tập", text: $newName)
                .textInputAutocapitalization(.sentences)
            Button("Tạo") { createCollection() }
            Button("Hủy", role: .cancel) { newName = "" }
        }
    }

    private func collectionRow(_ collection: BookCollection) -> some View {
        Button {
            toggle(collection.collectionId)
        } label: {
            HStack {
                Image(systemName: "folder")
                    .foregroundColor(.white)
                Text(collection.name)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                Spacer()
                if selected.contains(collection.collectionId) {
                    Image(systemName: "checkmark")
                        .foregroundColor(.white)
                }
            }
            .glassSheetCell()
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected.contains(collection.collectionId) ? .isSelected : [])
    }

    private func preloadSelection() {
        guard !didPreload else { return }
        didPreload = true
        selected = Set(
            collections
                .filter { collection in collection.books.contains(where: { $0.bookId == bookId }) }
                .map { $0.collectionId }
        )
    }

    private func toggle(_ id: String) {
        if selected.contains(id) {
            selected.remove(id)
        } else {
            selected.insert(id)
        }
    }

    private func createCollection() {
        let res = BookCollectionCoordinator.shared.createCollection(name: newName, in: modelContext)
        newName = ""
        switch res {
        case .success(let collection):
            selected.insert(collection.collectionId)
        case .failure(let err):
            ToastManager.shared.show(message: err.localizedDescription, type: .error)
        }
    }

    private func commit() {
        let res = BookCollectionCoordinator.shared.setMemberships(bookId: bookId, collectionIds: selected, in: modelContext)
        switch res {
        case .success:
            close()
        case .failure(let err):
            ToastManager.shared.show(message: err.localizedDescription, type: .error)
        }
    }

    /// Sheet đo trước ⇒ nơi trình bày đóng; đường `.sheet` cũ ⇒ `dismiss()` của SwiftUI.
    private func close() {
        if sheetActions.isPremeasured { sheetActions.dismiss() } else { dismiss() }
    }
}

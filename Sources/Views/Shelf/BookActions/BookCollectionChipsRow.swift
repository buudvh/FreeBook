import SwiftUI
import SwiftData

/// Hàng **bộ sưu tập** của sheet tuỳ chọn truyện (`BookActionSheet`, bản gọn 1.3.1195 — trước là mục "Bộ sưu tập" kiểu danh
/// sách): chip cuộn ngang "📁 Tên ×" cho mỗi bộ đang chứa truyện (× = bỏ khỏi bộ, truyện vẫn ở kệ), cuối hàng "+ Bộ sưu tập"
/// — chọn bộ có sẵn hoặc "Tạo bộ sưu tập mới…" (hộp nhập tên) ngay tại đây. Ghi qua `BookActionRunner` /
/// `BookCollectionCoordinator`.
struct BookCollectionChipsRow: View {
    let book: Book
    /// "truyện" / "video" / "audio" — chữ của hộp tạo bộ mới.
    let itemNoun: String

    @Environment(\.modelContext) private var modelContext

    @Query(sort: [SortDescriptor(\BookCollection.sortOrder), SortDescriptor(\BookCollection.createdAt)])
    private var allCollections: [BookCollection]

    @State private var showingCreateAlert = false
    @State private var newCollectionName = ""

    private var memberCollections: [BookCollection] {
        book.collections.sorted { lhs, rhs in
            lhs.sortOrder == rhs.sortOrder ? lhs.createdAt < rhs.createdAt : lhs.sortOrder < rhs.sortOrder
        }
    }

    private var availableCollections: [BookCollection] {
        let memberIds = Set(book.collections.map { $0.collectionId })
        return allCollections.filter { !memberIds.contains($0.collectionId) }
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(memberCollections) { collection in
                    collectionChip(collection)
                }
                addCollectionMenu
            }
        }
        .alert("Bộ sưu tập mới", isPresented: $showingCreateAlert) {
            TextField("Tên bộ sưu tập", text: $newCollectionName)
                .textInputAutocapitalization(.sentences)
            Button("Tạo") { createCollectionAndAdd() }
            Button("Hủy", role: .cancel) { newCollectionName = "" }
        } message: {
            Text("\(itemNoun.capitalized) sẽ được thêm vào bộ sưu tập vừa tạo.")
        }
    }

    private func collectionChip(_ collection: BookCollection) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "folder")
                .font(.caption)
                .foregroundColor(.secondary)
            Text(collection.name)
                .font(.subheadline)
                .lineLimit(1)
            Button {
                BookActionRunner.removeFromCollection(book, collectionId: collection.collectionId, in: modelContext)
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Bỏ khỏi \(collection.name)")
        }
        .padding(.leading, 10)
        .padding(.trailing, 2)
        .padding(.vertical, 2)
        .background(AppGlassSheetModifier.rowFill, in: Capsule())
    }

    private var addCollectionMenu: some View {
        Menu {
            ForEach(availableCollections) { collection in
                Button {
                    addToCollection(collection.collectionId)
                } label: {
                    Label(collection.name, systemImage: "folder")
                }
            }

            if !availableCollections.isEmpty {
                Divider()
            }

            Button {
                newCollectionName = ""
                showingCreateAlert = true
            } label: {
                Label("Tạo bộ sưu tập mới…", systemImage: "folder.badge.plus")
            }
        } label: {
            Label("Bộ sưu tập", systemImage: "plus")
                .font(.subheadline)
                .foregroundColor(.accentColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.accentColor.opacity(0.16), in: Capsule())
                .contentShape(Capsule())
        }
        .accessibilityLabel("Thêm vào bộ sưu tập")
    }

    private func addToCollection(_ collectionId: String) {
        let res = BookCollectionCoordinator.shared.addBook(bookId: book.bookId, toCollection: collectionId, in: modelContext)
        if case .failure(let err) = res {
            AppLogger.shared.log("❌ [BookActionSheet] Lỗi thêm vào bộ sưu tập: \(err.localizedDescription)")
            ToastManager.shared.show(message: err.localizedDescription, type: .error)
        }
    }

    private func createCollectionAndAdd() {
        let res = BookCollectionCoordinator.shared.createCollection(name: newCollectionName, in: modelContext)
        newCollectionName = ""
        switch res {
        case .success(let collection):
            addToCollection(collection.collectionId)
        case .failure(let err):
            ToastManager.shared.show(message: err.localizedDescription, type: .error)
        }
    }
}

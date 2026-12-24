import PhotosUI
import SwiftData
import SwiftUI

/// Thẻ popup **"Đổi ảnh bìa"** giữa màn, mở khi chạm bìa ở "Chi tiết sách" lúc đang sửa: chọn ảnh trong máy hoặc dán URL, bấm Lưu là đổi
/// ngay. Cùng dáng `SaveChoicePopup`. Trình bày qua `.bookCoverChangePopup(...)` — đừng dựng view này trực tiếp.
///
/// - Hai đường ảnh loại trừ nhau theo **thao tác sau cùng**: sửa ô URL thì bỏ ảnh đã chọn.
/// - Ảnh trong máy: ghi `covers/<sha>.jpg`, `Book.coverUrl` giữ nguyên. URL: tải ảnh xong mới ghi đè và lưu `coverUrl`; tải lỗi
///   thì bìa cũ còn nguyên (`BookCoverReplacer`).
@MainActor
struct BookCoverChangePopup: View {
    let book: Book
    let onClose: () -> Void

    @Environment(\.modelContext) private var modelContext

    @State private var urlText: String
    @State private var pickedItem: PhotosPickerItem?
    @State private var pickedData: Data?
    @State private var pickedImage: UIImage?
    @State private var isLoadingImage = false
    @State private var isSaving = false
    @State private var errorMessage = ""
    @State private var appeared = false

    init(book: Book, onClose: @escaping () -> Void) {
        self.book = book
        self.onClose = onClose
        _urlText = State(initialValue: book.coverUrl)
    }

    private var trimmedURL: String { urlText.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var canSave: Bool {
        !isSaving && !isLoadingImage && (pickedData != nil || !trimmedURL.isEmpty)
    }

    var body: some View {
        ZStack {
            Color.black
                .opacity(appeared ? 0.45 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { if !isSaving { onClose() } }
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("Đóng")

            card
                .frame(maxWidth: 320)
                .padding(.horizontal, 24)
                .scaleEffect(appeared ? 1 : 0.94)
                .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.18)) { appeared = true }
        }
        .onChange(of: pickedItem) { _, item in loadPickedImage(item) }
        .onChange(of: urlText) { _, _ in
            pickedItem = nil
            pickedData = nil
            pickedImage = nil
            errorMessage = ""
        }
        .appAccentTint()
    }

    private var card: some View {
        VStack(spacing: 14) {
            Text("Đổi ảnh bìa")
                .font(.headline)
            preview
            PhotosPicker(selection: $pickedItem, matching: .images, photoLibrary: .shared()) {
                Label("Chọn ảnh trong máy", systemImage: "photo.on.rectangle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(Color.accentColor.opacity(0.18), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text("Hoặc dán URL ảnh bìa")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    TextFieldClipboardButtons(text: $urlText)
                }
                TextField("https://...", text: $urlText)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .modifier(BookInfoFieldStyle())
            }
            if !errorMessage.isEmpty {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundColor(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 0) {
                Button("Huỷ", action: onClose)
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                Button(action: save) {
                    Group {
                        if isSaving { ProgressView().controlSize(.small) } else { Text("Lưu").fontWeight(.semibold) }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .disabled(!canSave)
            }
            .disabled(isSaving)
        }
        .padding(16)
        .background { DrawerGlassSheetBackground() }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .environment(\.colorScheme, .dark)
        // Chạm trong thẻ không rơi xuống lớp tối bên dưới.
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture {}
    }

    private var preview: some View {
        ZStack {
            if let pickedImage {
                Image(uiImage: pickedImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 90, height: 130)
                    .clipped()
            } else {
                BookCoverView(
                    bookId: book.bookId, coverUrl: book.coverUrl, width: 90, height: 130,
                    host: book.host, extensionPackageId: book.extensionPackageId
                )
            }
            if isLoadingImage { ProgressView() }
        }
        .cornerRadius(6)
    }

    private func loadPickedImage(_ item: PhotosPickerItem?) {
        guard let item else { return }
        isLoadingImage = true
        errorMessage = ""
        Task { @MainActor in
            let data = try? await item.loadTransferable(type: Data.self)
            // Người dùng đã đổi sang URL (`nil`) hoặc ảnh khác (lượt của ảnh đó tự hạ cờ) trong lúc nạp.
            guard pickedItem == item else {
                if pickedItem == nil { isLoadingImage = false }
                return
            }
            isLoadingImage = false
            guard let data, let image = UIImage(data: data) else {
                errorMessage = "Không đọc được ảnh vừa chọn."
                return
            }
            pickedData = data
            pickedImage = image
        }
    }

    private func save() {
        guard canSave else { return }
        isSaving = true
        errorMessage = ""
        let bookId = book.bookId
        let host = book.host
        let packageId = book.extensionPackageId
        let picked = pickedData
        let newURL = trimmedURL
        Task { @MainActor in
            defer { isSaving = false }
            do {
                if let picked {
                    try await BookCoverReplacer.replace(bookId: bookId, data: picked)
                } else {
                    try await BookCoverReplacer.replace(bookId: bookId, url: newURL, host: host, packageId: packageId)
                    if newURL != book.coverUrl {
                        let command = EditBookInfoCommand(
                            bookId: bookId, title: book.title, author: book.author, coverUrl: newURL
                        )
                        try BookTransactionCoordinator.shared.updateBookInfo(
                            command: command, recordsUserEdit: true, in: modelContext
                        ).get()
                    }
                }
                BookCoverRevisionStore.shared.bump(bookId: bookId)
                ToastManager.shared.show(message: "Đã đổi ảnh bìa", type: .success)
                onClose()
            } catch {
                AppLogger.shared.log("❌ [BookInfo] Đổi ảnh bìa lỗi: \(error.localizedDescription)")
                errorMessage = error.localizedDescription
            }
        }
    }
}

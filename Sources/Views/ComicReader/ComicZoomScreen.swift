import SwiftUI

/// Nội dung cover phóng to của màn đọc truyện tranh (1.3.837): `ComicZoomViewer` + sheet **Dịch** khi chạm một khối dịch.
/// Sheet phải gắn **trong** cover (màn đọc bên dưới đang trình bày cover nên không trình bày thêm sheet được).
///
/// Đóng sheet Dịch ⇒ `onDefinitionClosed` (màn đọc dịch lại, `revision` mới) ⇒ `translation` đổi ⇒ trình xem dịch lại lớp
/// của chính nó (`ComicZoomViewer.updateUIView`).
///
/// Góc trên trái: "Lưu vào Ảnh" / "Chia sẻ" ảnh đang xem — cùng kiểu viên tròn 38pt với nút đóng (UIKit, góc trên phải).
/// Ảnh lưu / chia sẻ là bản gốc (`fullResolutionImage`), không kèm lớp dịch.
struct ComicZoomScreen: View {
    let target: ComicZoomViewer.Target
    /// `nil` = truyện đang tắt dịch (không có lớp dịch, không mở được Dịch).
    let translation: ComicImageTranslationContext?
    let makeDefinitionRequest: (String) -> ComicDefinitionSheet.Request
    let onClose: () -> Void
    let onDefinitionClosed: () -> Void

    @State private var definitionRequest: ComicDefinitionSheet.Request?
    @State private var shareRequest: BrowserShareRequest?
    /// Đang lấy ảnh gốc / đang lưu ⇒ khoá hai nút, tránh bấm chồng.
    @State private var isWorking = false

    private static let buttonSize: CGFloat = 38

    var body: some View {
        // ZStack tôn trọng vùng an toàn: trình xem tràn màn, hai nút nằm dưới tai thỏ như nút đóng.
        ZStack(alignment: .topLeading) {
            ComicZoomViewer(
                image: target.image,
                request: target.request,
                translation: translation,
                onOpenDefinition: {
                    // Đang lấy ảnh gốc cho "Chia sẻ" ⇒ sheet chia sẻ sắp mở, không mở chồng Dịch.
                    guard !isWorking else { return }
                    definitionRequest = makeDefinitionRequest($0)
                },
                onClose: onClose
            )
            .ignoresSafeArea()
            imageActions
                .padding(.top, 8)
                .padding(.leading, 16)
        }
        .statusBarHidden(true)
        .sheet(item: $definitionRequest, onDismiss: onDefinitionClosed) { request in
            ComicDefinitionSheet(request: request)
        }
    }

    // MARK: - Lưu / chia sẻ

    private var imageActions: some View {
        HStack(spacing: 10) {
            circleButton("square.and.arrow.down", label: "Lưu vào Ảnh") {
                Task { await saveToPhotos() }
            }
            circleButton("square.and.arrow.up", label: "Chia sẻ") {
                Task { await share() }
            }
        }
        .disabled(isWorking)
        // Sheet gắn ở đây chứ không chồng lên `.sheet` Dịch của cùng một view.
        .sheet(item: $shareRequest) { request in
            ShareSheet(activityItems: request.items)
                .presentationDetents([.medium, .large])
        }
    }

    private func circleButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: Self.buttonSize, height: Self.buttonSize)
                .background(Circle().fill(Color.black.opacity(0.55)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    @MainActor
    private func saveToPhotos() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        let image = await fullResolutionImage()
        if let error = await BrowserPhotoSaver.save(image) {
            AppLogger.shared.log("❌ [ComicZoom] Không lưu được ảnh vào Ảnh: \(error.localizedDescription)")
            ToastManager.shared.show(message: "Không lưu được ảnh — kiểm tra quyền Ảnh trong Cài đặt", type: .error)
        } else {
            ToastManager.shared.show(message: "Đã lưu ảnh vào Ảnh", type: .success)
        }
    }

    @MainActor
    private func share() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        shareRequest = BrowserShareRequest(items: [await fullResolutionImage()])
    }

    /// Ảnh gốc của trang: byte từ cache đĩa của `ComicImageLoader` (màn đọc đã ghi khi hiện trang; truyện tải offline thì
    /// đọc file) — chỉ khi cache đã bị dọn mới tải lại từ nguồn. Lỗi / không giải mã được ⇒ bản đang hiện (đã thu nhỏ theo
    /// bề ngang màn).
    private func fullResolutionImage() async -> UIImage {
        if let data = try? await ComicImageLoader.shared.data(for: target.request), let image = UIImage(data: data) {
            return image
        }
        return target.image
    }
}

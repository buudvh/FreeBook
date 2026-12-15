import SwiftUI
import UIKit

/// Trình xem ảnh toàn màn của bài báo / bài diễn đàn — **vuốt ngang** qua mọi ảnh của chủ đề / bài (`RichImageGallery`, kế
/// hoạch 2026-12-15 mục 21 — anh Bửu; trước chỉ một ảnh). Mỗi trang là `RichZoomableImagePage` (chụm phóng 1×–5×, chạm đúp
/// 1× / 2,5×, ảnh bản đủ cỡ kèm header của bài).
///
/// Thanh trên: số thứ tự "3/12" (bộ nhiều ảnh), **Lưu** vào Ảnh (`BrowserPhotoSaver` — quyền chỉ thêm ảnh, toast kết quả),
/// **Chia sẻ** (`ShareSheet` trong `.sheet`), ✕ đóng. Lưu / chia sẻ dùng bản đủ cỡ của ảnh đang xem: chưa tải xong thì chờ
/// (`RichImageLoader` gộp với lượt tải của trang), nút hiện vòng xoay và khoá tới khi xong.
struct RichImageViewer: View {
    let gallery: RichImageGallery
    let onClose: () -> Void

    private enum Action {
        case save
        case share
    }

    private struct SharedImage: Identifiable {
        let id = UUID()
        let image: UIImage
    }

    @State private var index: Int
    @State private var busy: Action?
    @State private var sharedImage: SharedImage?

    init(gallery: RichImageGallery, onClose: @escaping () -> Void) {
        self.gallery = gallery
        self.onClose = onClose
        _index = State(initialValue: gallery.startIndex)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()
            TabView(selection: $index) {
                ForEach(Array(gallery.entries.enumerated()), id: \.offset) { position, entry in
                    RichZoomableImagePage(entry: entry, isCurrent: position == index)
                        .tag(position)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            topBar
        }
        .sheet(item: $sharedImage) { shared in
            ShareSheet(activityItems: [shared.image])
                .presentationDetents([.medium, .large])
        }
    }

    private var current: RichImageGallery.Entry? {
        gallery.entries.indices.contains(index) ? gallery.entries[index] : nil
    }

    // MARK: - Thanh trên

    private var topBar: some View {
        HStack(spacing: 4) {
            if gallery.entries.count > 1 {
                Text("\(index + 1)/\(gallery.entries.count)")
                    .font(.footnote.weight(.semibold).monospacedDigit())
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .frame(height: 38)
                    .background(Color.white.opacity(0.18), in: Capsule())
                    .accessibilityLabel("Ảnh \(index + 1) trên \(gallery.entries.count)")
            }
            Spacer(minLength: 0)
            roundButton(systemName: "square.and.arrow.down", label: "Lưu ảnh", action: .save) { save() }
            roundButton(systemName: "square.and.arrow.up", label: "Chia sẻ ảnh", action: .share) { share() }
            Button(action: onClose) {
                icon("xmark")
            }
            .accessibilityLabel("Đóng ảnh")
        }
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.top, 8)
    }

    private func roundButton(systemName: String, label: String, action: Action,
                             perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            if busy == action {
                ProgressView()
                    .tint(.white)
                    .frame(width: 38, height: 38)
                    .background(Color.white.opacity(0.18), in: Circle())
            } else {
                icon(systemName)
            }
        }
        .disabled(busy != nil || current == nil)
        .accessibilityLabel(label)
    }

    private func icon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
            .foregroundColor(.white)
            .frame(width: 38, height: 38)
            .background(Color.white.opacity(0.18), in: Circle())
    }

    // MARK: - Lưu / chia sẻ

    private func save() {
        guard busy == nil, let entry = current else { return }
        busy = .save
        Task { @MainActor in
            defer { busy = nil }
            guard let image = await Self.fullImage(entry) else {
                ToastManager.shared.show(message: "Chưa tải được ảnh này", type: .error)
                return
            }
            if let error = await BrowserPhotoSaver.save(image) {
                AppLogger.shared.log("❌ [RichImageViewer] Không lưu được ảnh: \(error.localizedDescription)")
                ToastManager.shared.show(message: "Không lưu được ảnh — kiểm tra quyền Ảnh trong Cài đặt", type: .error)
            } else {
                ToastManager.shared.show(message: "Đã lưu ảnh vào Ảnh", type: .success)
            }
        }
    }

    private func share() {
        guard busy == nil, let entry = current else { return }
        busy = .share
        Task { @MainActor in
            defer { busy = nil }
            guard let image = await Self.fullImage(entry) else {
                ToastManager.shared.show(message: "Chưa tải được ảnh này", type: .error)
                return
            }
            sharedImage = SharedImage(image: image)
        }
    }

    /// Bản đủ cỡ của ảnh (đã có ⇒ lấy ngay; đang tải ở trang ⇒ chờ chung lượt đó).
    private static func fullImage(_ entry: RichImageGallery.Entry) async -> UIImage? {
        await RichImageLoader.shared.image(url: entry.url, headers: entry.headers,
                                           maxPixelWidth: RichImageLoader.fullPixelWidth)
    }
}

import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Luồng "Chọn lại file" dùng chung cho màn Phim, nhạc trên Drive, trang phim và màn đọc tranh: bộ chọn file → ghép → hỏi lại
/// khi file khác tên lẫn dung lượng cũ → gắn vào mục cũ. Xong thì phát `MediaBackupCoordinator.installed`.
struct LocalMediaReattachModifier: ViewModifier {
    @Binding var request: LocalMediaReattacher.Request?

    @Environment(\.modelContext) private var modelContext
    @State private var pending: LocalMediaReattacher.Prepared?

    func body(content: Content) -> some View {
        content
            .sheet(item: $request) { value in
                DocumentPicker(
                    allowedContentTypes: Self.contentTypes(value.kind),
                    allowsMultipleSelection: value.kind == .video,
                    onPick: { urls in
                        request = nil
                        prepare(urls, value)
                    },
                    onCancel: { request = nil }
                )
            }
            .alert("File có đúng không?", isPresented: isAsking, presenting: pending) { prepared in
                Button("Gắn file này") {
                    pending = nil
                    commit(prepared)
                }
                Button("Huỷ", role: .cancel) {
                    pending = nil
                    LocalMediaReattacher.discard(prepared)
                }
            } message: { prepared in
                Text(prepared.question)
            }
    }

    private var isAsking: Binding<Bool> {
        Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })
    }

    private static func contentTypes(_ kind: ExtensionContentKind) -> [UTType] {
        if kind == .comic {
            return [.zip, UTType(filenameExtension: "cbz", conformingTo: .data)].compactMap { $0 }
        }
        return [.mpeg4Movie, .quickTimeMovie, UTType(filenameExtension: "m4v", conformingTo: .data)].compactMap { $0 }
    }

    private func prepare(_ urls: [URL], _ value: LocalMediaReattacher.Request) {
        guard !urls.isEmpty else { return }
        ToastManager.shared.show(message: "Đang kiểm tra file…", type: .info)
        Task {
            do {
                let prepared = try await Task.detached(priority: .userInitiated) {
                    try await LocalMediaReattacher.prepare(pickedURLs: urls, request: value)
                }.value
                if prepared.isCertain { commit(prepared) } else { pending = prepared }
            } catch {
                show(error)
            }
        }
    }

    private func commit(_ prepared: LocalMediaReattacher.Prepared) {
        let container = modelContext.container
        Task {
            do {
                let count = try await Task.detached(priority: .userInitiated) {
                    try await LocalMediaReattacher.commit(prepared)
                }.value
                let unit = prepared.request.kind == .comic ? "chương" : "tập"
                ToastManager.shared.show(message: "Đã gắn lại file cho \(count) \(unit)", type: .success)
            } catch {
                show(error)
            }
            MediaBackupCoordinator.shared.installed.send(prepared.request.bookId)
            await MediaBackupCoordinator.shared.rescan(container: container)
        }
    }

    private func show(_ error: Error) {
        AppLogger.shared.log("❌ [MediaImport] Gắn lại file lỗi: \(error.localizedDescription)")
        ToastManager.shared.show(message: "Không gắn được file: \(error.localizedDescription)", type: .error)
    }
}

extension View {
    func localMediaReattach(_ request: Binding<LocalMediaReattacher.Request?>) -> some View {
        modifier(LocalMediaReattachModifier(request: request))
    }
}

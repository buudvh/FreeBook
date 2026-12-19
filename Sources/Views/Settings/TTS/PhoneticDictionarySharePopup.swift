import SwiftUI

/// Bọc `dataImportModePopup` cho `PhoneticDictionaryShareRows` (popup phải gắn ngoài
/// ngăn kéo, hàng chọn nguồn nằm trong ngăn kéo).
struct PhoneticDictionarySharePopup: ViewModifier {
    @Binding var isPresented: Bool
    let destinationTool: String
    let source: OfflineTTSRegistry.Descriptor?
    let onImported: () -> Void

    func body(content: Content) -> some View {
        content.dataImportModePopup(
            isPresented: $isPresented,
            title: "Nhập từ điển phiên âm",
            message: source.map { "Từ \($0.shortName)" },
            confirmTitle: "Nhập",
            confirmSystemImage: "arrow.down.doc"
        ) { mode in
            guard let source else { return }
            Task {
                do {
                    let summary = try await PhoneticDictionaryImporter.importFromTTS(
                        sourceTool: source.tool, to: destinationTool, mode: mode
                    )
                    ToastManager.shared.show(
                        message: "Đã nhập từ \(source.shortName) — \(summary.message)",
                        type: .success
                    )
                    onImported()
                } catch {
                    ToastManager.shared.show(
                        message: "Nhập từ \(source.shortName) lỗi: \(error.localizedDescription)",
                        type: .error
                    )
                }
            }
        }
    }
}

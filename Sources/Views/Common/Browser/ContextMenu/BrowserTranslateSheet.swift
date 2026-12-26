import SwiftUI
import UIKit

/// Sheet "Dịch QT" của menu bôi đen trong trình duyệt (mockup "Mới 6"): bản gốc, bản dịch QT (dịch ngoài main bằng từ
/// điển chung — trình duyệt không gắn truyện), nút "Sao chép bản dịch" và "Tra từ điển" (mở sheet Tra từ điển cho
/// token có chữ Hán đầu tiên). Sheet nhỏ, vuốt xuống để đóng, không nút đóng.
struct BrowserTranslateSheet: View {
    /// Câu gốc — **đã** qua phồn → giản khi tab đang chuyển (store chuyển lúc bấm, 1.3.846) nên "Bản gốc" hiện đúng chữ
    /// đã chuyển và sheet chỉ còn bước dịch.
    let source: String

    /// Sheet Tra từ điển lồng — nơi mở giữ cờ (`BrowserContextActions.translateLookup`).
    @Binding var lookupRequest: BrowserLookupRequest?

    @State private var translated: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    section("Bản gốc") {
                        Text(source)
                            .font(.system(size: 14.5))
                            .foregroundStyle(.secondary)
                    }
                    section("Bản dịch") {
                        if let translated {
                            Text(translated)
                                .font(.system(size: 16))
                                .foregroundStyle(.primary)
                        } else {
                            ProgressView()
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    HStack(spacing: 8) {
                        BrowserCapsuleButton(title: "Sao chép bản dịch", action: { copyTranslation() }) {
                            AppGlyph.copy.image(size: 15)
                        }
                        .disabled(translated == nil)
                        BrowserCapsuleButton(title: "Tra từ điển", action: { openLookup() }) {
                            Image(systemName: "book")
                                .font(.system(size: 13, weight: .semibold))
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .pageTitle("Dịch QT")
            // Lần đầu 400 (1.3.1202, tính theo phần tử): tiêu đề 56 · "Bản gốc" 2 dòng 91 · "Bản dịch" 3 dòng 131 · hàng nút 36
            // · khoảng cách 28 · lề dưới 24 · vạch home 34. Từ lần sau: số đã nhớ; không đổi nấc khi đang mở (1.3.1201).
            .fittedSheet("Dịch QT trình duyệt", fallbackHeight: 400)
        }
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
        .task { await translate() }
        .sheet(item: $lookupRequest) { request in
            Group {
                BrowserDictionarySheet(request: request)
            }
            .appGlassSheet()
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.tertiary)
            content()
                .textSelection(.enabled)
                .lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private func translate() async {
        let text = source
        let result = await Task.detached(priority: .userInitiated) {
            ChineseTextPipeline.content(
                text, ChineseTextPipeline.Options(converts: false, translates: true, dictionaryBookId: nil)
            )
        }.value
        let trimmed = result.trimmingCharacters(in: .whitespacesAndNewlines)
        translated = trimmed.isEmpty ? source : result
    }

    private func copyTranslation() {
        guard let translated else { return }
        UIPasteboard.general.string = translated
        ToastManager.shared.show(message: "Đã sao chép bản dịch", type: .success)
    }

    private func openLookup() {
        lookupRequest = BrowserLookupRequest(context: source)
    }
}

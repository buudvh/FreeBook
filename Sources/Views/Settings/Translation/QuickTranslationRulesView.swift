import SwiftUI

/// Màn hình quản lý rule dịch (gọn lại ở 1.3.1262, anh Bửu duyệt mockup https://claude.ai/artifact/XSnn6HKC2A2JaSqascuib6
/// khung 1): hai nhóm.
/// - **Bộ rule**: hàng "Bộ chung · N rule · M tắt ›" và "Tên chương · N rule ›" (chạm mở danh sách — thay 7 hàng số liệu
///   + 2 lối vào danh sách cũ), hàng cam "N lỗi / cảnh báo ›" chỉ khi có, nút "Tải bộ rule mặc định" chỉ khi máy chưa
///   có rule. Nguồn đang dùng, mã bộ rule, giờ nạp, dòng quá phức tạp và lời giải thích nằm trong nút "?" của nhóm; cuối
///   bong bóng là lối vào "Hướng dẫn viết rule" (trước là một hàng riêng).
/// - **Cấu hình**: Cấu hình token rule, Thứ tự ưu tiên rule.
///
/// Trang "Thử nhanh một câu" đã bỏ — trùng sheet "Thử rule" mở từ pill đầu danh sách rule (ô "Chế độ token" của trang
/// đó dời vào sheet). Nhập / xuất / xoá bộ rule ở ngăn kéo "…" của danh sách và thẻ "Rule dịch" của Cài đặt dịch thuật
/// (xuất = một file đã bỏ rule tắt, `QuickTranslationRuleExporter`).
///
/// Bộ rule **không** đi kèm app — chưa tải thì pipeline dịch chạy đúng như trước khi có tính năng.
///
/// Ranh giới tầng: mọi thao tác file/mạng nằm ở `QuickTranslationRuleStore` (Service); View chỉ gọi
/// hàm store rồi tự phát toast.
struct QuickTranslationRulesView: View {
    @ObservedObject private var store = QuickTranslationRuleStore.shared
    @ObservedObject private var chapterStore = QuickTranslationRuleChapterStore.shared
    @ObservedObject private var disableStore = QuickTranslationRuleDisableStore.shared
    @AppStorage("isQuickTranslateRuleEnabled") private var isQuickTranslateRuleEnabled = true

    /// Rule bị tắt **vẫn** nằm trong `snapshot.rules` (để bật lại được và giữ `sourceLine`), nên số
    /// "đã nạp" không đổi nghĩa — chỗ này chỉ nói thêm bao nhiêu trong số đó đang không chạy.
    private var disabledCount: Int {
        guard let snapshot = store.currentSnapshot else { return 0 }
        let disabled = Set(disableStore.disabledPatterns(for: .global))
        return snapshot.rules.filter { disabled.contains($0.pattern) }.count
    }

    @State private var showingIssues = false
    @State private var showingGuide = false
    @State private var rejectedIssues: [QuickTranslationRuleIssue] = []
    @State private var dictionaryIssues: [QuickTranslationRuleIssue] = []

    private var allIssues: [QuickTranslationRuleIssue] {
        (rejectedIssues + store.status.issues + dictionaryIssues)
            .sorted { lhs, rhs in
                if lhs.severity != rhs.severity { return lhs.severity < rhs.severity }
                return lhs.sourceLine < rhs.sourceLine
            }
    }

    var body: some View {
        List { Group {
            ruleSetSection
            configurationSection
        }.glassSheetRows() }
        .backPageTitle("Quản lý rule dịch")
        .navigationDestination(isPresented: $showingGuide) { QuickTranslationRuleGuideView() }
        .onAppear {
            store.prewarm()
            dictionaryIssues = store.dictionaryIssues()
        }
        .sheet(isPresented: $showingIssues) {
            Group {
                QuickTranslationRuleIssueSheet(issues: allIssues)
                    .presentationDragIndicator(.visible)
            }
            .appGlassSheet()
        }
    }

    // MARK: - Bộ rule

    @ViewBuilder
    private var ruleSetSection: some View {
        Section {
            if !isQuickTranslateRuleEnabled {
                Label("Rule đang tắt trong Cài đặt — màn hình này vẫn xem và sửa được.", systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundColor(.orange)
            }

            NavigationLink {
                QuickTranslationRuleListView(extraIssues: dictionaryIssues)
            } label: {
                LabeledContent {
                    Text(globalSummary)
                } label: {
                    Label("Bộ chung", systemImage: "list.number")
                }
            }

            // Bộ rule tên chương (1.3.683): file riêng, chỉ áp khi dịch tên chương.
            NavigationLink {
                QuickTranslationRuleListView(scope: .chapterTitle)
            } label: {
                LabeledContent {
                    Text("\(chapterStore.ruleCount) rule")
                } label: {
                    Label("Tên chương", systemImage: "list.bullet.rectangle")
                }
            }

            if !allIssues.isEmpty {
                Button {
                    showingIssues = true
                } label: {
                    HStack {
                        Label("\(allIssues.count) lỗi / cảnh báo", systemImage: "exclamationmark.triangle")
                            .foregroundColor(.orange)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(.secondary)
                    }
                }
            }

            // Chỉ khi máy chưa có rule: bộ mặc định dùng để **bắt đầu**, và nút này ghi đè bộ đang chạy — người dùng đã
            // sửa/nhập bộ riêng rồi thì đó là một cú mất dữ liệu chỉ cách một lần bấm. Xoá bộ rule (`ruleCount` về 0)
            // là nút hiện lại.
            if store.status.ruleCount == 0 {
                Button {
                    downloadDefaultRules()
                } label: {
                    HStack {
                        Label("Tải bộ rule mặc định", systemImage: "arrow.down.circle")
                        Spacer()
                        if store.isDownloading {
                            ProgressView()
                        }
                    }
                }
                .disabled(store.isDownloading)
            }
        } header: {
            SectionHelpHeader("Bộ rule", texts: ruleSetHelp, actionTitle: "Hướng dẫn viết rule") {
                showingGuide = true
            }
        }
    }

    /// "1.234 rule · 12 tắt" — phần "tắt" chỉ khi có; chưa có bộ nào ⇒ "Chưa có rule".
    private var globalSummary: String {
        guard store.status.isLoaded else { return "Chưa có rule" }
        let count = store.status.ruleCount
        return disabledCount > 0 ? "\(count) rule · \(disabledCount) tắt" : "\(count) rule"
    }

    /// Nội dung nút "?" của nhóm Bộ rule: thông tin bộ đang chạy (trước là các hàng số liệu) rồi lời giải thích.
    private var ruleSetHelp: [Text] {
        var texts: [Text] = []
        var info = "Đang dùng: \(store.status.sourceLabel)"
        if !store.status.sourceHash.isEmpty {
            info += " · mã \(store.status.sourceHash)"
        }
        if let loadedAt = store.status.loadedAt {
            info += " · nạp \(loadedAt.formatted(date: .abbreviated, time: .shortened))"
        }
        texts.append(Text(info))
        if !store.status.complexRuleLines.isEmpty {
            let lines = store.status.complexRuleLines.prefix(6).map { String($0) }.joined(separator: ", ")
            texts.append(Text("Rule quá phức tạp (dòng): \(lines)").foregroundColor(.orange))
        }
        texts.append(Text("Rule chạy sau khi chuyển Phồn thể → Giản thể và trước khi tách từ. Chỉ vùng khớp rule bị thay, phần còn lại vẫn dịch bằng từ điển như cũ."))
        texts.append(Text("Bộ rule mặc định tải từ HuggingFace (\(QuickTranslationRuleStore.ruleFileName)), kiểm tra trước khi thay bộ đang chạy. Nút tải chỉ hiện khi máy chưa có rule vì nó ghi đè bộ đang chạy — cần tải lại thì xoá bộ rule chung trước (menu … của danh sách)."))
        texts.append(Text("Nhập, xuất (một file, bỏ rule đang tắt) và xoá bộ rule nằm ở menu … của danh sách và ở thẻ **Rule dịch** của Cài đặt dịch thuật."))
        return texts
    }

    // MARK: - Cấu hình

    private var configurationSection: some View {
        Section(header: Text("Cấu hình")) {
            NavigationLink(destination: QuickTranslationRuleTokenSettingsView()) {
                Label("Cấu hình token rule", systemImage: "switch.2")
            }

            NavigationLink(destination: QuickTranslationRulePrioritySettingsView()) {
                Label("Thứ tự ưu tiên rule", systemImage: "arrow.up.arrow.down")
            }
        }
    }

    // MARK: - Thao tác

    private func downloadDefaultRules() {
        Task {
            let outcome = await store.downloadDefaultRules()
            handle(outcome, successVerb: "Đã tải và nạp")
        }
    }

    /// Dịch `LoadOutcome` của lượt tải bộ mặc định sang toast (lỗi nặng ⇒ mở sheet lỗi).
    private func handle(_ outcome: QuickTranslationRuleStore.LoadOutcome, successVerb: String) {
        switch outcome {
        case .success(let ruleCount, let warningCount):
            rejectedIssues = []
            dictionaryIssues = store.dictionaryIssues()
            let suffix = warningCount > 0 ? ", \(warningCount) cảnh báo" : ""
            ToastManager.shared.show(message: "\(successVerb) \(ruleCount) rule\(suffix).", type: .success)
        case .rejected(let issues):
            rejectedIssues = issues
            showingIssues = true
            ToastManager.shared.show(
                message: "File có \(issues.count) dòng lỗi nặng — bộ rule đang chạy không đổi.",
                type: .error
            )
        case .failure(let message):
            ToastManager.shared.show(message: message, type: .error)
        }
    }
}

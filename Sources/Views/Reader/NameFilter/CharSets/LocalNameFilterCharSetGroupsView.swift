import SwiftUI
import UniformTypeIdentifiers

/// Trang **"Bộ chữ của luật"** (1.3.1167, anh Bửu: "nếu có rule lọc name dựa vào đuôi, tiền tố hay gì đó có danh sách ký
/// tự thì hãy làm màn quản lý hết cho tôi") — đẩy vào `NavigationStack` của màn Lọc name local từ hàng cùng tên ở mục Danh
/// sách. Ba nhóm (Đuôi / Chữ đầu name / Chữ trong, cạnh name — `LocalNameFilterCharSetID.Group`), mỗi hàng một bộ: tên + số
/// mục + "đã sửa" khi khác bản gốc ⇒ màn của bộ (`LocalNameFilterCharSetListView`). Ngăn kéo `…`: Xuất tất cả (một file các
/// đoạn `[TÊN_PYTHON]`, Python tham chiếu đọc được qua env `CHARSETS`), Nhập tất cả (cùng định dạng, ba cách nhập), Khôi
/// phục mặc định tất cả. Chỉ có bản Chung; sửa có hiệu lực từ lần lọc sau.
struct LocalNameFilterCharSetGroupsView: View {
    typealias ID = LocalNameFilterCharSetID
    typealias Store = LocalNameFilterCharSetStore

    private static let title = "Bộ chữ của luật"

    @State private var counts: [ID: Int] = [:]
    @State private var modified: Set<ID> = []
    @State private var showingMenu = false
    @State private var confirmingRestore = false
    @State private var exportedFile: LocalNameFilterListExport.File?
    @State private var showingFilePicker = false

    var body: some View {
        List { Group {
            ForEach(ID.Group.allCases, id: \.self) { group in
                Section {
                    ForEach(group.members) { charSet in
                        NavigationLink {
                            LocalNameFilterCharSetListView(charSet: charSet)
                        } label: {
                            row(charSet)
                        }
                    }
                } header: {
                    if group == ID.Group.allCases.first {
                        SectionHelpHeader(group.title, paragraphs: [
                            "Các bộ chữ / cụm chữ mà luật lọc name dùng để dò ứng viên, phân loại và bỏ rác. Mỗi bộ xoá, thêm, nhập, xuất và khôi phục về bản gốc được.",
                            "Khác danh sách **Hậu tố / Tiền tố** (chỉ để ghép nghĩa), **Họ** và **Không phải name** (chặn đúng cụm) — các danh sách đó vẫn ở mục Danh sách.",
                            "Sửa có hiệu lực **từ lần lọc sau**, cho mọi truyện. Sửa sai thì vào bộ đó chọn **Khôi phục mặc định**."
                        ])
                    } else {
                        Text(group.title)
                    }
                }
            }
        }.glassSheetRows() }
        .backPageTitle(Self.title)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showingMenu = true
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                        .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Tuỳ chọn Bộ chữ của luật")
            }
        }
        .sideDrawerMenu(isPresented: $showingMenu, title: Self.title) {
            SideDrawerActionRow("Nhập tất cả", systemImage: "square.and.arrow.down") {
                showingFilePicker = true
            }
            SideDrawerActionRow("Xuất tất cả", systemImage: "square.and.arrow.up") {
                exportAll()
            }
            SideDrawerActionRow("Khôi phục mặc định tất cả", systemImage: "arrow.uturn.backward", role: .destructive) {
                confirmingRestore = true
            }
            .disabled(modified.isEmpty)
        }
        .sheet(item: $exportedFile) { file in
            ShareSheet(activityItems: [file.url])
        }
        .dataImportFilePicker(
            isPresented: $showingFilePicker,
            allowedContentTypes: [.plainText, .text],
            title: "Nhập các bộ chữ của luật"
        ) { url, mode in
            importAll(url, mode: mode)
        }
        .confirmationDialog("Khôi phục mọi bộ chữ về bản gốc?", isPresented: $confirmingRestore, titleVisibility: .visible) {
            Button("Khôi phục \(modified.count) bộ đã sửa", role: .destructive) { restoreAll() }
            Button("Hủy", role: .cancel) {}
        } message: {
            Text("Bỏ mọi chỉnh sửa ở các bộ chữ của luật. Có hiệu lực từ lần lọc sau.")
        }
        .onAppear { reload() }
    }

    private func row(_ charSet: ID) -> some View {
        let count = LocalNameFilterAffixKindFilterBar.formattedCount(counts[charSet] ?? 0)
        return HStack(spacing: 8) {
            Text(verbatim: charSet.title)
                .foregroundColor(.primary)
            Spacer(minLength: 8)
            if modified.contains(charSet) {
                Text("đã sửa")
                    .font(.caption)
                    .foregroundColor(.orange)
            }
            Text(verbatim: "\(count) \(charSet.unitNoun)")
                .foregroundColor(.secondary)
                .monospacedDigit()
        }
    }

    private func reload() {
        let all = Store.shared.allEntries()
        counts = all.mapValues(\.count)
        modified = Set(ID.allCases.filter { Store.shared.isModified($0) })
    }

    private func exportAll() {
        let content = Store.shared.exportAllContent()
        do {
            exportedFile = try LocalNameFilterListExport.write(content, fileStem: "BoChuCuaLuat", isBookScope: false)
        } catch {
            AppLogger.shared.log("❌ [LọcName] Không xuất được các bộ chữ: \(error.localizedDescription)")
            ToastManager.shared.show(message: "Không xuất được file: \(error.localizedDescription)", type: .error)
        }
    }

    private func importAll(_ url: URL, mode: DataImportMode) {
        let result = Store.shared.importAll(at: url, mode: mode)
        reload()
        switch result {
        case .success(let outcome):
            ToastManager.shared.show(message: outcome.summary(unit: "mục"), type: .success)
        case .failure(let failure):
            AppLogger.shared.log("❌ [LọcName] Không nhập được các bộ chữ: \(failure.message)")
            ToastManager.shared.show(message: "Lỗi nhập bộ chữ: \(failure.message)", type: .error)
        }
    }

    private func restoreAll() {
        let restored = modified.count
        Store.shared.restoreAllDefaults()
        reload()
        ToastManager.shared.show(message: "Đã khôi phục \(restored) bộ chữ về bản gốc", type: .success)
    }
}

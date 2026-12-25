import SwiftUI

/// Màn "Trí nhớ AI" (mockup https://claude.ai/artifact/U9viMyBdByhESrX6iEvsWL khung 7): tab "Truyện này" là danh sách mục
/// ghi nhớ có dẫn chứng, sửa là lưu ngay; tab "Trí nhớ tổng" là quy tắc dùng chung cho mọi truyện.
public struct BookAIMemorySheet: View {
    let bookId: String
    let currentChapterIndex: Int
    let onOpenChapter: (Int) -> Void

    private enum Tab: Hashable {
        case book
        case global
    }

    private enum EditorTarget: Hashable {
        case add
        case edit(BookAIMemoryEntry)
    }

    @Environment(\.dismiss) private var dismiss
    @State private var tab: Tab = .book
    @State private var entries: [BookAIMemoryEntry] = []
    @State private var filter: BookAIMemoryEntry.Kind?
    @State private var editorTarget: EditorTarget?
    @State private var deleting: BookAIMemoryEntry?
    @State private var showsClearAlert = false
    @State private var globalMemory = ""

    public init(bookId: String, currentChapterIndex: Int, onOpenChapter: @escaping (Int) -> Void) {
        self.bookId = bookId
        self.currentChapterIndex = currentChapterIndex
        self.onOpenChapter = onOpenChapter
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Phạm vi trí nhớ", selection: $tab) {
                    Text("Truyện này").tag(Tab.book)
                    Text("Trí nhớ tổng").tag(Tab.global)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

                switch tab {
                case .book:
                    filterChips
                    bookList
                case .global:
                    BookAIGlobalMemoryForm(text: $globalMemory)
                }
            }
            .pageTitle("Trí nhớ AI")
            .presentationDragIndicator(.visible)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    switch tab {
                    case .book:
                        Button { editorTarget = .add } label: {
                            Image(systemName: "plus")
                                .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                                .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight, alignment: .trailing)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Thêm ghi nhớ")
                    case .global:
                        Button("Lưu") {
                            BookAIMemoryStore.shared.saveGlobalMemory(globalMemory)
                            ToastManager.shared.show(message: "Đã lưu trí nhớ tổng", type: .success)
                            dismiss()
                        }
                        .headerTextButton()
                    }
                }
            }
            .navigationDestination(item: $editorTarget) { target in
                switch target {
                case .add: BookAIMemoryEntryEditor(entry: nil, onSave: save)
                case .edit(let entry): BookAIMemoryEntryEditor(entry: entry, onSave: save)
                }
            }
            .alert("Xoá ghi nhớ này?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { entry in
                Button("Huỷ", role: .cancel) {}
                Button("Xoá", role: .destructive) {
                    change { memory in memory.entries.removeAll { $0.id == entry.id } }
                }
            } message: { entry in
                Text(entry.subject.isEmpty ? entry.text : entry.subject)
            }
            .alert("Xoá toàn bộ trí nhớ truyện này?", isPresented: $showsClearAlert) {
                Button("Huỷ", role: .cancel) {}
                Button("Xoá hết", role: .destructive) { change { $0.entries = [] } }
            } message: {
                Text("\(entries.count) mục sẽ mất, không lấy lại được.")
            }
            .onAppear {
                entries = BookAIMemoryStore.shared.loadMemory(for: bookId).entries
                if globalMemory.isEmpty { globalMemory = BookAIMemoryStore.shared.loadGlobalMemory() }
            }
        }
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("Tất cả", count: entries.count, kind: nil)
                ForEach(BookAIMemoryEntry.Kind.allCases) { kind in
                    chip(kind.title, count: entries.filter { $0.kind == kind }.count, kind: kind)
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 4)
    }

    private func chip(_ title: String, count: Int, kind: BookAIMemoryEntry.Kind?) -> some View {
        let isOn = filter == kind
        return Button { filter = kind } label: {
            Text("\(title) \(count)")
                .font(.footnote.weight(isOn ? .semibold : .regular))
                .foregroundColor(isOn ? .white : .primary)
                .padding(.horizontal, 12)
                .frame(minHeight: 36)
                .background(isOn ? Color.purple : Color(uiColor: .tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var bookList: some View {
        let shown = entries.filter { filter == nil || $0.kind == filter }
        return List { Group {
            Section {
                if shown.isEmpty {
                    Text(entries.isEmpty ? "Chưa ghi nhớ gì về truyện này." : "Không có mục nào loại này.")
                        .foregroundColor(.secondary)
                }
                ForEach(shown) { entry in
                    BookAIMemoryEntryRow(
                        entry: entry,
                        onEdit: { editorTarget = .edit(entry) },
                        onDelete: { deleting = entry },
                        onOpenChapter: onOpenChapter
                    )
                }
            } header: {
                Text("Đã đọc tới chương \(currentChapterIndex + 1)")
            } footer: {
                Text("AI chỉ ghi được điều có câu trích đúng trong chương đã đọc. Chương sau vị trí đọc bị chặn để không lộ nội dung.")
            }

            if !entries.isEmpty {
                Section {
                    Button("Xoá toàn bộ trí nhớ truyện này", role: .destructive) { showsClearAlert = true }
                }
            }
        }.glassSheetRows() }
    }

    private func save(_ entry: BookAIMemoryEntry) {
        change { memory in
            if let index = memory.entries.firstIndex(where: { $0.id == entry.id }) {
                memory.entries[index] = entry
            } else {
                memory.entries.append(entry)
            }
        }
    }

    private func change(_ body: (inout BookAIMemory) -> Void) {
        do {
            entries = try BookAIMemoryStore.shared.update(bookId: bookId, body).entries
        } catch {
            AppLogger.shared.log("❌ Lỗi lưu trí nhớ AI: \(error.localizedDescription)")
            ToastManager.shared.show(message: "Không lưu được trí nhớ: \(error.localizedDescription)", type: .error)
        }
    }
}

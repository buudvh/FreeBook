import SwiftUI

/// Sheet **chọn Trình đọc** kiểu F + ghim (anh Bửu duyệt mockup 20/12/2026): segmented một hàng
/// Tất cả / Yêu thích / Hệ thống / Offline / Online trên đầu, mỗi hàng trình gọn (tên ngắn + badge
/// nhóm + sao ghim ★), trình ghim ưu tiên đầu danh sách Tất cả và hiện riêng ở Yêu thích.
/// Vuốt trái / phải trên sheet chuyển segment kế / trước (anh Bửu 21/12/2026), kèm chuyển động trượt
/// theo hướng vuốt; cử chỉ chỉ nhận vuốt ngang rõ (ngang trội dọc) nên không xung đột cuộn dọc danh
/// sách, chạm chọn trình và bấm sao ghim. Segment đã chọn được nhớ bền (`ttsReaderPickerSegment`) —
/// mở lại sheet vào đúng segment lần trước, qua cả tắt mở app. Sheet một nấc cố định đặt ở
/// `ttsReaderEnginePickerSheet`.
/// Chỉ thay UI chọn trình — chọn trình vẫn gán `TTSManager.tool` như menu cũ, mọi hành vi TTS giữ nguyên.
struct TTSReaderEnginePickerSheet: View {
    /// Nhóm trình đọc — quyết định segment và badge.
    enum Group: String, CaseIterable {
        case system, offline, online

        var badgeTitle: String {
            switch self {
            case .system: return "Hệ thống"
            case .offline: return "Offline"
            case .online: return "Online"
            }
        }

        var badgeColor: Color {
            switch self {
            case .system: return Color(red: 0.75, green: 0.75, blue: 0.80)
            case .offline: return TTSVoiceBadge.lightColor
            case .online: return TTSVoiceBadge.onlineColor
            }
        }
    }

    struct Item: Identifiable {
        /// `TTSManager.tool` của trình đọc.
        let tool: String
        /// Tên ngắn trên hàng (bỏ hậu tố "(Offline)" / "(Hệ thống Apple)").
        let title: String
        let group: Group

        var id: String { tool }
    }

    /// Segment lọc trên đầu sheet.
    enum Segment: String, CaseIterable {
        case all, favorites, system, offline, online

        var title: String {
            switch self {
            case .all: return "Tất cả"
            case .favorites: return "Yêu thích"
            case .system: return "Hệ thống"
            case .offline: return "Offline"
            case .online: return "Online"
            }
        }
    }

    let items: [Item]
    /// Trình đọc đang dùng (`TTSManager.tool`).
    let selection: String
    /// Chọn trình — gán trình đọc như menu cũ.
    let onSelect: (String) -> Void

    /// Có ⇒ hàng đầu "không chọn trình nào" với chữ này (Giọng dự phòng), chọn ⇒ `onSelect("")`.
    let noneTitle: String?

    init(
        items: [Item],
        selection: String,
        noneTitle: String? = nil,
        segmentKey: String = "ttsReaderPickerSegment",
        onSelect: @escaping (String) -> Void
    ) {
        self.items = items
        self.selection = selection
        self.noneTitle = noneTitle
        self.onSelect = onSelect
        _segmentRaw = AppStorage(wrappedValue: Segment.all.rawValue, segmentKey)
    }

    /// Ô lọc nhóm chỉ hiện nhóm có trình đọc; mọi trình cùng một nhóm thì ô nhóm thừa.
    private var segments: [Segment] {
        let groups = Set(items.map(\.group))
        guard groups.count > 1 else { return [.all, .favorites] }
        return Segment.allCases.filter { segment in
            switch segment {
            case .all, .favorites: return true
            case .system: return groups.contains(.system)
            case .offline: return groups.contains(.offline)
            case .online: return groups.contains(.online)
            }
        }
    }

    @Environment(\.dismiss) private var dismiss
    /// Segment đã chọn lần trước, lưu bền qua tắt mở app — mở sheet vào đúng segment đó.
    @AppStorage private var segmentRaw: String
    /// Hướng chuyển segment gần nhất (+1 vuốt trái sang kế, -1 vuốt phải về trước) — hướng trượt của danh sách.
    @State private var segmentSlideDirection = 1

    private var segment: Segment {
        let stored = Segment(rawValue: segmentRaw) ?? .all
        return segments.contains(stored) ? stored : .all
    }
    /// Trình đã ghim, lưu bền qua các lần mở app — mỗi dòng một `tool`.
    @AppStorage("ttsReaderPinnedTools") private var pinnedToolsRaw = ""

    private var pinnedTools: [String] {
        pinnedToolsRaw.split(separator: "\n").map(String.init)
    }

    private func isPinned(_ tool: String) -> Bool {
        pinnedTools.contains(tool)
    }

    private func togglePin(_ tool: String) {
        var pinned = pinnedTools
        if let index = pinned.firstIndex(of: tool) {
            pinned.remove(at: index)
        } else {
            pinned.append(tool)
        }
        pinnedToolsRaw = pinned.joined(separator: "\n")
    }

    /// Danh sách theo segment: mọi segment đều đưa trình ghim yêu thích lên đầu
    /// (anh Bửu 2026-12-21), giữ thứ tự gốc trong từng phần; Yêu thích = chỉ trình ghim.
    private var visibleItems: [Item] {
        let filtered: [Item]
        switch segment {
        case .all:
            filtered = items
        case .favorites:
            filtered = items.filter { isPinned($0.tool) }
        case .system:
            filtered = items.filter { $0.group == .system }
        case .offline:
            filtered = items.filter { $0.group == .offline }
        case .online:
            filtered = items.filter { $0.group == .online }
        }
        return filtered.filter { isPinned($0.tool) } + filtered.filter { !isPinned($0.tool) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                segmentBar
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                Divider()
                // `SwiftUI.Group`: enum `Group` lồng trong struct che mất `Group` của SwiftUI.
                SwiftUI.Group {
                    if segment == .favorites && visibleItems.isEmpty {
                        emptyFavorites
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 0) {
                                if let noneTitle, segment == .all {
                                    noneRow(noneTitle)
                                    Divider().padding(.leading, 44)
                                }
                                ForEach(visibleItems) { item in
                                    row(item)
                                    Divider().padding(.leading, 44)
                                }
                            }
                        }
                    }
                }
                // Đổi segment (chạm ô hoặc vuốt) ⇒ danh sách trượt theo hướng chuyển, cuộn về đầu segment mới.
                .id(segment)
                .transition(.asymmetric(
                    insertion: .move(edge: segmentSlideDirection > 0 ? .trailing : .leading).combined(with: .opacity),
                    removal: .move(edge: segmentSlideDirection > 0 ? .leading : .trailing).combined(with: .opacity)
                ))
            }
            .pageTitle("Trình đọc")
            // Vuốt ngang chuyển segment: `simultaneousGesture` + chỉ nhận khi ngang trội dọc rõ ⇒ cuộn dọc
            // danh sách, chạm hàng và bấm sao vẫn hoạt động như cũ.
            .simultaneousGesture(segmentSwipeGesture)
        }
    }

    /// Vuốt trái ⇒ segment kế, vuốt phải ⇒ segment trước; ở hai đầu thì đứng yên (không vòng lại).
    private var segmentSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                let dx = value.translation.width
                let dy = value.translation.height
                guard abs(dx) > 50, abs(dx) > abs(dy) * 1.5 else { return }
                moveSegment(by: dx < 0 ? 1 : -1)
            }
    }

    private func moveSegment(by delta: Int) {
        let all = segments
        guard let current = all.firstIndex(of: segment) else { return }
        let next = current + delta
        guard all.indices.contains(next) else { return }
        segmentSlideDirection = delta
        withAnimation(.easeInOut(duration: 0.25)) {
            segmentRaw = all[next].rawValue
        }
    }

    private func selectSegment(_ option: Segment) {
        let all = segments
        if let current = all.firstIndex(of: segment), let target = all.firstIndex(of: option), target != current {
            segmentSlideDirection = target > current ? 1 : -1
        }
        withAnimation(.easeInOut(duration: 0.25)) {
            segmentRaw = option.rawValue
        }
    }

    /// Segmented năm mục khoá **một hàng**: mỗi ô chia đều bề ngang, chữ nhỏ không xuống dòng/cắt.
    private var segmentBar: some View {
        HStack(spacing: 2) {
            ForEach(segments, id: \.self) { option in
                Button {
                    selectSegment(option)
                } label: {
                    Text(option.title)
                        .font(.system(size: 12.5, weight: segment == option ? .semibold : .regular))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .foregroundColor(segment == option ? .accentColor : .primary)
                        .background(
                            segment == option ? Color.accentColor.opacity(0.18) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 7)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(segment == option ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
        // Chỉ báo ô đang chọn chuyển động theo segment (chạm ô hay vuốt đều vậy).
        .animation(.easeInOut(duration: 0.25), value: segment)
    }

    private var emptyFavorites: some View {
        VStack(spacing: 8) {
            Image(systemName: "star")
                .font(.title3)
                .foregroundColor(.secondary)
            Text("Chưa ghim trình đọc nào")
                .font(.subheadline.weight(.semibold))
            Text("Bấm ★ ở một trình đọc để ghim vào Yêu thích.")
                .font(.footnote)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }

    private func noneRow(_ title: String) -> some View {
        Button {
            onSelect("")
            dismiss()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "checkmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.accentColor)
                    .frame(width: 20)
                    .opacity(selection.isEmpty ? 1 : 0)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                Spacer(minLength: 8)
            }
            .padding(.leading, 16)
            .padding(.trailing, 8)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selection.isEmpty ? .isSelected : [])
    }

    private func row(_ item: Item) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.accentColor)
                .frame(width: 20)
                .opacity(item.tool == selection ? 1 : 0)
                .accessibilityHidden(true)
            Text(item.title)
                .font(.subheadline)
                .lineLimit(1)
                .truncationMode(.tail)
            TTSVoiceBadge(
                title: item.group.badgeTitle,
                color: item.group.badgeColor,
                accessibilityText: "Nhóm \(item.group.badgeTitle)"
            )
            Spacer(minLength: 8)
            Button {
                togglePin(item.tool)
            } label: {
                Image(systemName: isPinned(item.tool) ? "star.fill" : "star")
                    .font(.subheadline)
                    .foregroundColor(isPinned(item.tool) ? .yellow : .secondary)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPinned(item.tool) ? "Bỏ ghim \(item.title)" : "Ghim \(item.title)")
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .onTapGesture {
            onSelect(item.tool)
            dismiss()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(item.title)
        .accessibilityAddTraits(item.tool == selection ? .isSelected : [])
    }
}

extension View {
    /// Trình bày sheet chọn trình đọc. `segmentKey`: nơi nhớ ô lọc — mỗi chỗ dùng một khoá để không đổi ô của chỗ khác.
    func ttsReaderEnginePickerSheet(
        isPresented: Binding<Bool>,
        segmentKey: String = "ttsReaderPickerSegment",
        items: [TTSReaderEnginePickerSheet.Item],
        selection: String,
        noneTitle: String? = nil,
        onSelect: @escaping (String) -> Void
    ) -> some View {
        sheet(isPresented: isPresented) {
            Group {
                TTSReaderEnginePickerSheet(
                    items: items,
                    selection: selection,
                    noneTitle: noneTitle,
                    segmentKey: segmentKey,
                    onSelect: onSelect
                )
                .presentationDragIndicator(.visible)
                // Một nấc cố định (anh Bửu 21/12/2026: "cố định 1 nấc... đừng có nó kéo đc lên large"):
                // danh sách trình cuộn trong nấc này, không kéo sheet lên large được.
                .presentationDetents([.fraction(0.72)])
            }
            .appGlassSheet()
        }
    }
}

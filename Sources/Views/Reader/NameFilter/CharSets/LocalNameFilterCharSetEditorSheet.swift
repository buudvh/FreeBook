import SwiftUI

/// Sheet **thêm / sửa một mục** của một bộ chữ của luật lọc (1.3.1167) = màn **Sửa từ** chế độ danh sách
/// (`DictEntryEditSheet` + `DictEntryEditListMode`, như "Không phải name": chỉ hàng chữ gốc chọn được + hàng token, không ô
/// nghĩa). Bộ **Đuôi dò name** thêm khối **Loại** (Địa danh / Tổ chức / Thuật ngữ / Nhân danh) sau hàng token. Badge
/// "<tên bộ> · Chung". Mở từ nút `+` (khoá rỗng ⇒ "Thêm từ") hoặc chạm thân hàng của `LocalNameFilterCharSetListView`.
/// Chỗ trình bày bọc `Group { … }.appGlassSheet()`.
///
/// Luật + trùng qua `LocalNameFilterCharSetStore.entryError` (bộ một-chữ chỉ nhận đúng một chữ — chọn nhiều chữ ⇒ dòng lỗi
/// đỏ); ghi do màn danh sách làm (`onSave` trả chuỗi lỗi ⇒ sheet giữ nguyên).
struct LocalNameFilterCharSetEditorSheet: View {
    typealias ID = LocalNameFilterCharSetID
    typealias Store = LocalNameFilterCharSetStore
    typealias Kind = LocalNameFilter.SuffixKind

    let id: ID
    /// Mục đang sửa (đuôi dò: `chữ|loại`); `nil` = thêm mới.
    let original: String?
    /// (mục sẽ lưu, mục đang sửa nếu thay) ⇒ lỗi hoặc `nil`.
    let onSave: (_ entry: String, _ replacing: String?) -> String?

    @State private var kind: Kind

    init(id: ID, original: String?, onSave: @escaping (_ entry: String, _ replacing: String?) -> String?) {
        self.id = id
        self.original = original
        self.onSave = onSave
        let parsed = original.flatMap { Store.parseDetectionEntry($0) }
        _kind = State(initialValue: parsed?.kind ?? .place)
    }

    private var isDetection: Bool { id.unit == .detectionSuffix }

    /// Chữ gốc hiện ở màn Sửa từ (đuôi dò bỏ phần loại).
    private var originalKey: String {
        guard let original else { return "" }
        return isDetection ? (Store.parseDetectionEntry(original)?.key ?? original) : original
    }

    private var originalKind: Kind? {
        original.flatMap { Store.parseDetectionEntry($0)?.kind }
    }

    /// Chữ gốc ⇒ mục lưu.
    private func entry(for key: String) -> String {
        isDetection ? Store.detectionEntry(key: key, kind: kind) : key
    }

    /// `replacing` của màn Sửa từ là chữ gốc đang sửa ⇒ mục đang sửa.
    private func replacedEntry(_ replacingKey: String?) -> String? {
        guard let replacingKey, replacingKey == originalKey else { return nil }
        return original
    }

    var body: some View {
        DictEntryEditSheet(
            originalKey: originalKey,
            originalValue: "",
            dictType: .vietPhrase, // chỉ nuôi badge mặc định — `badgeText` thay
            scopeBookId: nil,
            chipBookId: nil,
            existingValue: { _ in nil },
            onUpdate: { _, _ in },
            onAddEntry: { _, _ in },
            onDefinitionsChanged: {},
            badgeText: "\(id.title) · Chung",
            listMode: DictEntryEditListMode(
                showsMeaning: false,
                keyError: { key, replacing in
                    Store.shared.entryError(entry(for: key), in: id, replacing: replacedEntry(replacing))
                },
                save: { key, _, replacing in onSave(entry(for: key), replacedEntry(replacing)) },
                isExtraDirty: isDetection && original != nil && kind != originalKind,
                extraRows: kindExtraRows
            )
        )
    }

    /// Hàng phụ của màn Sửa từ: chỉ bộ đuôi dò có khối Loại.
    private var kindExtraRows: ((String, String) -> AnyView)? {
        guard isDetection else { return nil }
        return { _, _ in AnyView(kindRow) }
    }

    /// Khối Loại như sheet sửa hậu tố (nhãn trái, chọn phân đoạn).
    private var kindRow: some View {
        HStack(spacing: 10) {
            Text("Loại")
                .font(.subheadline)
                .frame(width: 86, alignment: .leading)
            Picker("Loại", selection: $kind) {
                ForEach(Kind.allCases, id: \.self) { option in
                    Text(LocalNameFilterSuffixRow.kindLabel(option)).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        .frame(minHeight: 40)
        .padding(.horizontal, 12)
        .padding(.vertical, 2)
        .background(Color.secondary.opacity(0.08))
        .cornerRadius(8)
    }
}

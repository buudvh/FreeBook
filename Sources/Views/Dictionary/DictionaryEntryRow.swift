import SwiftUI

/// Một dòng từ vựng trong `DictionaryListView`: **chạm thân hàng** (chữ + khoảng trống tới cụm icon) mở màn sửa, cụm
/// icon cùng cỡ, cùng padding theo thứ tự cố định `[Chuyển] [Xóa]` (bỏ icon bút chì). Không bọc cả hàng trong `Button`:
/// vùng nội dung dùng `onTapGesture`, icon / `Menu` là nút `.borderless` nên chạm icon không mở màn sửa. Trợ năng có
/// thao tác "Sửa".
///
/// Icon giữa là COPY sang **ba đích còn lại** của {VP, Name} × {Riêng, Chung} (nguồn giữ nguyên):
/// - Đang ở danh sách **Chung** → "Chuyển trong Chung" (loại kia, chung custom — 1.3.1188, anh Bửu: "thêm 1 option chuyển qua
///   vp/name chung riêng đang thiếu") rồi "Chuyển qua Riêng" (VP riêng / Name riêng), đích Riêng luôn là truyện của màn Từ
///   điển đang mở (`contextBookId`), không có danh sách chọn truyện. Không xác định được truyện ⇒ mục Riêng chỉ báo lỗi.
/// - Đang ở danh sách **Riêng** → "Chuyển trong Riêng" (loại kia, riêng của cùng truyện — 1.3.1188) rồi "Chuyển qua Chung"
///   (VP chung custom / Name chung custom), chỉ ghi lớp custom.
struct DictionaryEntryRow: View {
    let entry: DictEntry
    /// Loại của danh sách đang mở (VP / Name) — đích "Chuyển trong …" là loại còn lại.
    let dictType: DictType
    /// `true` khi dòng này thuộc danh sách Chung (đích chuyển là Riêng của truyện hiện tại).
    let isGlobalScope: Bool
    /// bookId của màn Từ điển đang mở; `nil` = không xác định được truyện hiện tại.
    let contextBookId: String?
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onCopy: (DictType, DictionaryTransferTarget) -> Void
    let onMissingContext: () -> Void

    var body: some View {
        HStack {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.key)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(entry.value)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .contentShape(Rectangle())
            .onTapGesture { onEdit() }

            transferButton

            Button {
                onDelete()
            } label: {
                Image(systemName: "trash")
                    .foregroundColor(.red)
                    .font(.subheadline)
            }
            .buttonStyle(.borderless)
            .padding(.leading, 8)
            .accessibilityLabel("Xóa từ \(entry.key)")
        }
        .accessibilityAction(named: "Sửa") { onEdit() }
    }

    @ViewBuilder
    private var transferButton: some View {
        Menu {
            if isGlobalScope {
                Section("Chuyển trong Chung") {
                    copyButton(otherType, .globalCustom)
                }
                Section("Chuyển qua Riêng") {
                    if let bid = contextBookId {
                        copyButton(.vietPhrase, .privateBook(bookId: bid))
                        copyButton(.names, .privateBook(bookId: bid))
                    } else {
                        // Không xác định được truyện hiện tại: chỉ báo lý do, tuyệt đối không copy đi đâu.
                        Button {
                            onMissingContext()
                        } label: {
                            Label("Chưa rõ truyện hiện tại", systemImage: "exclamationmark.triangle")
                        }
                    }
                }
            } else {
                if let bid = contextBookId {
                    Section("Chuyển trong Riêng") {
                        copyButton(otherType, .privateBook(bookId: bid))
                    }
                }
                Section("Chuyển qua Chung") {
                    copyButton(.vietPhrase, .globalCustom)
                    copyButton(.names, .globalCustom)
                }
            }
        } label: {
            transferIcon(color: .white)
        }
        .menuStyle(.borderlessButton)
        .padding(.leading, 8)
        .accessibilityLabel("Chuyển \(entry.key) sang từ điển khác")
    }

    /// Loại còn lại của danh sách (VP ⇄ Name).
    private var otherType: DictType { dictType == .names ? .vietPhrase : .names }

    private func copyButton(_ type: DictType, _ target: DictionaryTransferTarget) -> some View {
        Button {
            onCopy(type, target)
        } label: {
            Label(DictionaryEntryTransferAction.destinationLabel(destinationType: type, target: target),
                  systemImage: type == .names ? "person.text.rectangle" : "textformat")
        }
    }

    private func transferIcon(color: Color) -> some View {
        Image(systemName: "arrow.left.arrow.right")
            .foregroundColor(color)
            .font(.subheadline)
    }
}

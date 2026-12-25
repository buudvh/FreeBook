import SwiftUI

/// Bảng do công cụ tiện ích trả về, cuộn ngang khi rộng hơn màn.
struct ReaderAIToolTableView: View {
    let table: AIExtensionToolOutput.Table

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                GridRow {
                    ForEach(Array(table.columns.enumerated()), id: \.offset) { _, column in
                        Text(column).font(.caption.weight(.semibold)).foregroundColor(.secondary)
                    }
                }
                Divider()
                ForEach(Array(table.rows.enumerated()), id: \.offset) { _, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                            Text(cell).font(.footnote).frame(maxWidth: 200, alignment: .leading)
                        }
                    }
                }
            }
            .padding(12)
        }
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
        .textSelection(.enabled)
    }
}

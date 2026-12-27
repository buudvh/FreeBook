import SwiftUI

/// Một hàng của màn "Phim, nhạc trên Drive". Thanh tiến độ luôn giữ chỗ nên hàng không đổi chiều cao khi bắt đầu tải.
struct MediaBackupRow: View {
    let entry: MediaBackupEntry
    let active: MediaBackupCoordinator.ActiveTransfer?
    let onMenu: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: entry.kind.systemImage)
                .font(.system(size: 17))
                .foregroundStyle(Color.accentColor)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.title)
                    .font(.body)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                ProgressView(value: active?.fraction ?? 0)
                    .progressViewStyle(.linear)
                    .opacity(active == nil ? 0 : 1)
            }
            Text(statusText)
                .font(.caption.weight(.semibold))
                .foregroundStyle(statusColor)
                .lineLimit(1)
                .fixedSize()
            // `.borderless`: trong hàng của `List`, nút mặc định biến cả hàng thành vùng bấm.
            Button(action: onMenu) {
                Image(systemName: "ellipsis")
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Tuỳ chọn \(entry.title)")
        }
    }

    private var subtitle: String {
        var pieces = [entry.kind.displayName]
        if entry.kind == .video, entry.parts.count > 1 { pieces.append("\(entry.parts.count) tập") }
        if entry.bytes > 0 { pieces.append(BackupSizeEstimator.format(entry.bytes)) }
        return pieces.joined(separator: " · ")
    }

    private var statusText: String {
        if let active {
            return "\(active.direction == .upload ? "Đang tải" : "Đang về") \(Int(active.fraction * 100))%"
        }
        switch entry.status {
        case .uploaded: return "Đã lên Drive"
        case .notUploaded: return "Chưa tải"
        case .missingOnDevice: return "Có trên Drive"
        case .missingEverywhere: return "Không có"
        case .driveOnly: return "Chỉ còn trên Drive"
        }
    }

    private var statusColor: Color {
        if active != nil { return .accentColor }
        switch entry.status {
        case .uploaded: return .green
        case .notUploaded, .missingOnDevice: return .yellow
        case .missingEverywhere: return .red
        case .driveOnly: return .secondary
        }
    }
}

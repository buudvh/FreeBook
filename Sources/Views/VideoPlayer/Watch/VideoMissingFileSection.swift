import SwiftUI

/// Phần "Thiếu file" của trang phim nhập từ máy: hai nút lấy lại file và danh sách tập kèm trạng thái. Hiện khi có ít nhất một
/// tập không còn file, thay dải ô tập.
struct VideoMissingFileSection: View {
    let model: VideoWatchModel
    let episodes: [VideoPlaybackSession.Episode]
    let missing: Set<Int>
    let onSelect: (VideoPlaybackSession.Episode) -> Void

    @ObservedObject private var coordinator = MediaBackupCoordinator.shared
    /// Tập đang chọn để lấy file; `nil` = mọi tập thiếu.
    @State private var selectedIndex: Int?

    /// Tập thiếu file của phim nhập từ máy; rỗng khi chưa đọc xong kho hoặc không phải phim nhập từ máy.
    static func missingEpisodes(model: VideoWatchModel, episodes: [VideoPlaybackSession.Episode]) -> Set<Int> {
        guard LocalMediaPackage.isLocalMedia(packageId: model.request.packageId),
              let summary = VideoOfflineLibrary.shared.summaries[model.bookId] else { return [] }
        return Set(episodes.filter { !$0.isSection }.map(\.index)).subtracting(summary.completedEpisodes)
    }

    private var playable: [VideoPlaybackSession.Episode] { episodes.filter { !$0.isSection } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(headline)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(1)
            MissingMediaButtons(
                bookId: model.bookId, title: model.displayTitle, kind: .video,
                episodeIndex: selectedIndex.flatMap { missing.contains($0) ? $0 : nil }
            )
            Text("Chọn lại file thì phim giữ nguyên tên, bìa và chỗ đang xem dở. File phải đúng tên hoặc đúng dung lượng cũ, khác thì app hỏi lại.")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.6))
                .fixedSize(horizontal: false, vertical: true)
            Text("Tập phim")
                .font(.headline)
                .foregroundStyle(.white)
            LazyVStack(spacing: 0) {
                ForEach(playable) { episode in
                    row(episode)
                    if episode.id != playable.last?.id {
                        Divider().overlay(Color.white.opacity(0.08)).padding(.leading, 46)
                    }
                }
            }
            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(.horizontal, 16)
    }

    private var headline: String {
        if let selectedIndex, missing.contains(selectedIndex), let episode = playable.first(where: { $0.index == selectedIndex }) {
            return "Đang chọn: \(episode.displayTitle)"
        }
        return missing.count == playable.count
            ? "Phim này chưa có file trên máy đang dùng" : "\(missing.count)/\(playable.count) tập thiếu file"
    }

    /// Chạm tập còn file ⇒ phát; chạm tập thiếu ⇒ chọn riêng tập đó cho hai nút trên (chạm lại để bỏ chọn).
    private func row(_ episode: VideoPlaybackSession.Episode) -> some View {
        let isMissing = missing.contains(episode.index)
        let isSelected = isMissing && selectedIndex == episode.index
        return Button {
            if isMissing {
                selectedIndex = isSelected ? nil : episode.index
            } else {
                onSelect(episode)
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "film")
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 3) {
                    Text(episode.displayTitle)
                        .font(.body)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(detail(episode))
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(isMissing ? "Thiếu file" : "Xem được")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isMissing ? Color.yellow : Color.green)
            }
            .padding(.horizontal, 12)
            .frame(height: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func detail(_ episode: VideoPlaybackSession.Episode) -> String {
        var pieces: [String] = []
        if let point = model.resumePoint, point.episodeIndex == episode.index, point.seconds > 0 {
            pieces.append("Xem tới \(VideoTimelineRow.format(Double(point.seconds)))")
        }
        let part = coordinator.entry(bookId: model.bookId)?.parts.first { $0.metadata.part == episode.index }
        if let bytes = part?.bytes, bytes > 0 { pieces.append(BackupSizeEstimator.format(bytes)) }
        return pieces.isEmpty ? "Tập \(episode.index + 1)" : pieces.joined(separator: " · ")
    }
}

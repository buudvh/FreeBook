import SwiftUI

/// Trang "Nguồn nhạc và giấy phép" của sheet Nhạc nền. Giấy phép CC BY buộc ghi tên bản gốc, tác giả, giấy phép và thay
/// đổi ngay trong app; chạm một bài thì mở trang gốc.
struct TTSMusicCreditsView: View {
    private static let groups = TTSMusicGroup.allCases.filter { $0 != .downloaded && $0 != .custom }

    var body: some View {
        Form { Group {
            Section {
                Text("Nhạc của Kevin MacLeod (incompetech.com), giấy phép Creative Commons: By Attribution 4.0. Tiếng môi trường của các tác giả trên Freesound.")
                Text("Bản trong app đã cắt đoạn, trộn đuôi vào đầu để lặp không hở, cân lại âm lượng và nén lại.")
                licenseLink("Giấy phép CC BY 4.0", "https://creativecommons.org/licenses/by/4.0/")
                licenseLink("Giấy phép CC0 1.0", "https://creativecommons.org/publicdomain/zero/1.0/")
            }
            ForEach(Self.groups) { group in
                Section(group.title) {
                    ForEach(TTSMusicTrack.all.filter { $0.group == group }) { track in
                        row(track)
                    }
                }
            }
        }.glassSheetRows() }
        .font(.subheadline)
        .backPageTitle("Nguồn nhạc")
    }

    @ViewBuilder
    private func licenseLink(_ title: String, _ address: String) -> some View {
        if let url = URL(string: address) { Link(title, destination: url) }
    }

    @ViewBuilder
    private func row(_ track: TTSMusicTrack) -> some View {
        if let url = URL(string: track.source) {
            Link(destination: url) {
                HStack {
                    details(track)
                    Spacer(minLength: 8)
                    Image(systemName: "arrow.up.right").foregroundStyle(.secondary)
                }
            }
        } else {
            details(track)
        }
    }

    private func details(_ track: TTSMusicTrack) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(track.title).foregroundStyle(Color.primary)
            Text("\"\(track.work)\" của \(track.author), \(track.license)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.leading)
    }
}

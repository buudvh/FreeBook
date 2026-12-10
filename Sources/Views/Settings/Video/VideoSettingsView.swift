import SwiftUI

/// Màn **Video & âm thanh** (Cài đặt › Đọc & Nghe › Video & âm thanh; màn Video từ 1.3.740, gộp màn Âm thanh ở 1.3.1262
/// — anh Bửu duyệt mockup https://claude.ai/artifact/XSnn6HKC2A2JaSqascuib6 khung 5) — gom cài đặt của trình phát phim:
/// - Nhóm **Khi mở phim**: "Tự phát khi mở phim" (`VideoAutoplayPolicy`, cùng khoá với hàng đầu ngăn kéo `⋯` của trình
///   phát; dời từ section Đọc & Nghe) và "Tắt tiếng khi mở phim" (`VideoMutePolicy`; dời từ màn Nội dung nhạy cảm).
/// - Nhóm **Khi hết phim**: "Tự sang phim đề xuất" (`VideoAutoNextPolicy`, cùng khoá với hàng thứ hai ngăn kéo `⋯`).
/// - Nhóm **Khi rời app**: "Rời app thì thu phim vào hub" (`VideoLeaveAppPolicy`, mặc định bật).
/// - Nhóm **Vuốt xuống trình phát**: kiểu thu nhỏ (hub / cửa sổ nhỏ) khi vuốt xuống khung phim ở màn dọc, riêng phim thường / phim NSFW
///   (`VideoMinimizePolicy`). Tiện ích ghi đè được ở mục Video của Cấu hình tiện ích. Nút ⌄ luôn thu nhỏ vào hub.
/// - Nhóm cuối **Âm thanh · khi hết bài**: "Tự phát bài gợi ý" của trình nghe âm thanh (`AudioAutoNextPolicy`, cùng khoá
///   với công tắc trong ngăn kéo `…` của màn nghe) — trước là cả màn Âm thanh riêng chỉ có hàng này.
///
/// Mọi giá trị đọc/ghi bằng `@AppStorage` trên đúng khoá tầng nền đọc — đổi là có hiệu lực từ lượt kế tiếp.
struct VideoSettingsView: View {
    /// Mặc định bật — khớp `VideoAutoplayPolicy.isEnabled` (khoá chưa ghi = bật).
    @AppStorage(VideoAutoplayPolicy.defaultsKey) private var autoplaysOnOpen = VideoAutoplayPolicy.defaultValue
    /// Mặc định bật — khớp `VideoAutoNextPolicy.isEnabled`.
    @AppStorage(VideoAutoNextPolicy.defaultsKey) private var autoNextSuggest = VideoAutoNextPolicy.defaultValue
    /// Mặc định bật — khớp `VideoLeaveAppPolicy.isEnabled`.
    @AppStorage(VideoLeaveAppPolicy.defaultsKey) private var collapsesOnLeaveApp = VideoLeaveAppPolicy.defaultValue
    /// Cùng khoá `VideoMutePolicy` đọc lúc mở phim mới; mặc định `nsfwOnly`.
    @AppStorage(VideoMutePolicy.defaultsKey) private var mutePolicy: VideoMutePolicy = VideoMutePolicy.defaultValue
    @AppStorage(VideoMinimizePolicy.normalDefaultsKey) private var normalMinimize: VideoMinimizeStyle = VideoMinimizePolicy.defaultValue
    @AppStorage(VideoMinimizePolicy.nsfwDefaultsKey) private var nsfwMinimize: VideoMinimizeStyle = VideoMinimizePolicy.defaultValue
    /// Mặc định bật — khớp `AudioAutoNextPolicy.isEnabled` (khoá chưa ghi = bật).
    @AppStorage(AudioAutoNextPolicy.defaultsKey) private var audioAutoNextSuggest = AudioAutoNextPolicy.defaultValue

    var body: some View {
        Form { Group {
            Section {
                Toggle(isOn: $autoplaysOnOpen) {
                    Label("Tự phát khi mở phim", systemImage: "play.circle")
                }
                Picker(selection: $mutePolicy) {
                    ForEach(VideoMutePolicy.allCases) { policy in
                        Text(policy.title).tag(policy)
                    }
                } label: {
                    Label("Tắt tiếng khi mở phim", systemImage: "speaker.slash")
                }
                .pickerStyle(.navigationLink)
            } header: {
                SectionHelpHeader("Khi mở phim", paragraphs: [
                    "**Tự phát khi mở phim**: bấm vào phim là phát ngay, đúng tập đang xem dở. Tắt thì khung phim hiện bìa và nút ▶, bấm mới phát; phim khác đang chạy nền vẫn chạy tiếp tới lúc đó.",
                    "**Tắt tiếng khi mở phim**: chỉ áp khi mở một phim mới. Mở lại phim đang thu nhỏ hay đổi tập giữ nguyên tiếng. Phim tắt tiếng thì TTS vẫn đọc tiếp.",
                    "Phim NSFW đang phát còn tắt tiếng theo tuỳ chọn này khi bấm Home của màn xem, khi tắt công tắc NSFW hoặc khi rời app: phim thu vào hub và phát tiếp, không dừng. Chọn «Không» thì giữ tiếng."
                ])
            }

            Section {
                Toggle(isOn: $autoNextSuggest) {
                    Label("Tự sang phim đề xuất", systemImage: "forward.end.circle")
                }
            } header: {
                SectionHelpHeader("Khi hết phim", paragraphs: [
                    "**Tự sang phim đề xuất**: xem hết tập cuối thì phát ngay phim đầu tiên của nhóm đề xuất đầu tiên, ở mọi nơi: màn xem, cửa sổ nhỏ, hub hay khi app chạy nền. Phát luôn dù tắt \"Tự phát khi mở phim\", giữ tiếng như phim vừa xem.",
                    "Phim đã phát trong cùng một chuỗi tự sang bị bỏ qua để không lặp qua lại. Phim nhúng trang web không báo lúc hết phim nên không tự sang."
                ])
            }

            Section {
                Toggle(isOn: $collapsesOnLeaveApp) {
                    Label("Rời app thì thu phim vào hub", systemImage: "rectangle.portrait.and.arrow.right")
                }
            } header: {
                SectionHelpHeader("Khi rời app", paragraphs: [
                    "**Rời app thì thu phim vào hub**: khoá màn hình hoặc vuốt về màn hình chính lúc đang có phim (ở màn xem hay cửa sổ nhỏ) thì phim vào hub và phát tiếp chỉ tiếng, không dừng. Quay lại app, phim nằm ở mục Video của hub, chạm để mở lại. Kéo Trung tâm điều khiển xuống không tính là rời app.",
                    "Kèm luật như nút Home của màn xem: phim NSFW tắt tiếng theo \"Tắt tiếng khi mở phim\"; công tắc NSFW đang bật thì tắt rồi về trang gốc Khám phá. Tắt công tắc này thì màn giữ nguyên, rời app phim chỉ phát tiếng như cũ."
                ])
            }

            Section {
                minimizePicker("Phim thường", systemImage: "film", selection: $normalMinimize)
                minimizePicker("Phim NSFW", systemImage: "eye.slash", selection: $nsfwMinimize)
            } header: {
                SectionHelpHeader("Vuốt xuống trình phát", paragraphs: [
                    "Vuốt xuống khung phim ở màn dọc thì khung phim co theo tay. **Thu nhỏ vào hub**: nhả tay thì phim bay vào nút hub, chạy nền, điều khiển ở mục Video của hub. **Cửa sổ nhỏ**: phim thành cửa sổ nhỏ ở góc dưới phải, nổi trên mọi màn; kéo bám mép trái/phải, thả lên nút hub để thu vào hub, thả vào vòng ✕ ở đáy để tắt, chạm để mở lại.",
                    "Phim nhúng trang web không vào được cửa sổ nhỏ, thu nhỏ vào hub. Nút ⌄ luôn thu nhỏ vào hub. Thu nhỏ không dừng phim; rời app thì phim chỉ phát tiếng (xem \"Khi rời app\").",
                    "Từng tiện ích chỉnh riêng được ở mục Video của Cấu hình tiện ích."
                ])
            }

            Section {
                Toggle(isOn: $audioAutoNextSuggest) {
                    Label("Tự phát bài gợi ý", systemImage: "forward.end.circle")
                }
            } header: {
                SectionHelpHeader("Âm thanh · khi hết bài", paragraphs: [
                    "**Tự phát bài gợi ý**: nghe hết bài lẻ, hoặc hết album khi đang tắt lặp, thì phát ngay mục đầu tiên của nhóm gợi ý đầu tiên của nguồn: bài lẻ sang bài gợi ý, playlist sang playlist liên quan. Chạy cả khi màn nghe đã thu nhỏ, ở màn khoá hay khi app chạy nền.",
                    "Mục đã phát trong cùng một chuỗi tự phát bị bỏ qua để không lặp qua lại. Mỗi mục tự phát được lưu vào Lịch sử như khi tự mở. Đang lặp album hoặc lặp một bài thì album không bao giờ hết nên không tự phát."
                ])
            }
        }.glassSheetRows() }
        .backPageTitle("Video & âm thanh")
    }

    private func minimizePicker(
        _ title: String,
        systemImage: String,
        selection: Binding<VideoMinimizeStyle>
    ) -> some View {
        Picker(selection: selection) {
            ForEach(VideoMinimizeStyle.allCases) { style in
                Text(style.title).tag(style)
            }
        } label: {
            Label(title, systemImage: systemImage)
        }
        .pickerStyle(.menu)
    }
}

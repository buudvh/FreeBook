import SwiftUI

/// Trang **"Hướng dẫn tạo phím tắt"** của trình đọc "Siri giọng hay (Phím tắt)" (2026-12-13) — mở từ thẻ "Phím tắt" của
/// Cài đặt TTS. Từng bước dựng phím tắt (vòng lặp hỏi việc → tạo tiếng → gửi tiếng) + tự động hoá "Khi mở LiveContainer".
///
/// Tên hành động ghi tiếng Việt kèm tên tiếng Anh trong ngoặc: chưa đối chiếu được nhãn tiếng Việt của từng bản iOS (máy
/// Windows, chưa thử máy) — tìm theo tên tiếng Anh nếu nhãn khác. Giao thức ở `SiriShortcutHTTPConnection`.
struct SiriShortcutGuideView: View {
    @AppStorage(SiriShortcutTTSSettings.shortcutNameKey) private var shortcutName = SiriShortcutTTSSettings.defaultShortcutName

    var body: some View {
        Form { Group {
            Section {
                copyRow("URL hỏi việc", value: SiriShortcutTTSSettings.nextURL, message: "Đã chép URL hỏi việc")
                copyRow("URL gửi tiếng", value: SiriShortcutTTSSettings.audioURLPrefix, message: "Đã chép URL gửi tiếng")
            } header: {
                Text("Hai URL dùng trong phím tắt")
            }

            Section {
                step(1, "Mở app **Phím tắt** (*Shortcuts*) › **+** tạo phím tắt mới, đặt tên **\(shortcutName)** (đúng tên ở thẻ Phím tắt — nút \"Chạy phím tắt\" gọi theo tên).")
                step(2, "Thêm **Chờ** (*Wait*) **2 giây** — để app kịp bật máy chủ khi phím tắt chạy lúc mở app.")
                step(3, "Thêm **Lặp lại** (*Repeat*), số lần **9999**. Các bước 4–9 đặt **bên trong** vòng lặp.")
                step(4, "**Lấy nội dung của URL** (*Get Contents of URL*): dán **URL hỏi việc**. Phương thức để mặc định **GET**.")
                step(5, "**Lấy giá trị từ điển** (*Get Dictionary Value*): lấy **Giá trị** cho khoá `text` trong *Nội dung của URL*.")
                step(6, "**Nếu** (*If*): *Giá trị từ điển* **có giá trị bất kỳ** (*has any value*). Các bước 7–9 đặt trong nhánh Nếu.")
                step(7, "**Tạo âm thanh nói từ văn bản** (*Make Spoken Audio from Text*): văn bản = *Giá trị từ điển* (chữ vừa lấy). Mở rộng hành động, chọn **Giọng** Siri tiếng Việt; tốc độ / cao độ để mặc định (app tự chỉnh tốc độ phát).")
                step(8, "**Lấy giá trị từ điển** (*Get Dictionary Value*): khoá `id` trong *Nội dung của URL* (chạm vào biến, chọn đúng kết quả của bước 4).")
                step(9, "**Lấy nội dung của URL** (*Get Contents of URL*): dán **URL gửi tiếng** rồi chèn biến *Giá trị từ điển* (id ở bước 8) vào **cuối** URL. Mở rộng: Phương thức **POST**, Thân yêu cầu (*Request Body*) **Tệp** (*File*) = *Âm thanh nói* (*Spoken Audio*).")
                step(10, "**Ngoài** vòng lặp, cuối phím tắt: **Chạy phím tắt** (*Run Shortcut*) — chọn chính **\(shortcutName)** để chạy lại khi hết 9999 vòng.")
            } header: {
                Text("Tạo phím tắt")
            }

            Section {
                step(1, "App Phím tắt › tab **Tự động hoá** (*Automation*) › **+** › **Ứng dụng** (*App*).")
                step(2, "Chọn **LiveContainer**, tích **Được mở** (*Is Opened*), bỏ tích **Được đóng** (*Is Closed*).")
                step(3, "Chọn **Chạy ngay lập tức** (*Run Immediately*) — có thể tắt \"Thông báo khi chạy\". Tiếp › chọn phím tắt **\(shortcutName)**.")
            } header: {
                Text("Tự chạy khi mở app")
            }

            Section {
                note("Mở app (tự động hoá chạy phím tắt) ⇒ thẻ Phím tắt ở Cài đặt TTS báo **đang kết nối** ⇒ bấm nghe. Phím tắt chưa chạy thì giọng dự phòng đọc thay (mục \"Khi giọng online lỗi\").")
                note("App không phát tiếng ở nền một lúc có thể bị iOS cho ngủ ⇒ máy chủ tắt ⇒ phím tắt báo lỗi rồi dừng. Mở lại app là tự động hoá chạy lại. Bấm **Chạy phím tắt** thì app Phím tắt hiện lên — quay lại app ngay.")
                note("**Chưa thử trên máy**: hành động tạo tiếng có chọn được giọng Siri không (không có giọng Siri trong danh sách thì báo lại), phím tắt có chạy lâu ở nền / khi khoá màn hình không, app Phím tắt có gọi được `http://127.0.0.1` không.")
                note("Nhãn hành động có thể khác chút theo bản iOS — tìm theo tên tiếng Anh trong ngoặc.")
            } header: {
                Text("Lưu ý")
            }
        }.glassSheetRows() }
        .backPageTitle("Hướng dẫn phím tắt")
    }

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number)")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundColor(.accentColor)
                .frame(minWidth: 18, alignment: .trailing)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func copyRow(_ title: String, value: String, message: String) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .lineLimit(1)
                Text(value)
                    .font(.caption.monospaced())
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 8)
            Button {
                ClipboardCopier.copy(value, message: message)
            } label: {
                AppGlyph.copy.image(size: 17)
                    .foregroundColor(.accentColor)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Chép \(title)")
        }
    }
}

import SwiftUI

/// Thẻ **"Phím tắt"** của Cài đặt TTS khi trình đọc là "Siri giọng hay (Phím tắt)" (2026-12-13) — ngay dưới "Tốc độ".
///
/// Hàng cao cố định (luật thiết kế màn của anh Bửu — không hàng nào xổ ra): trạng thái (hai dòng, đổi chữ tại chỗ mỗi giây),
/// "Chạy phím tắt", tên phím tắt, hai URL + mã bí mật (nút chép — `ClipboardCopier`, có toast), cổng, "Hướng dẫn tạo phím
/// tắt ›". Giải thích sau nút "?". Mọi giá trị đọc / ghi qua `SiriShortcutTTSSettings`; trạng thái đọc bản sao dưới khoá của
/// `SiriShortcutJobHub` / `SiriShortcutHTTPServer` (không observe gì — `TimelineView` 1 s, chỉ khi thẻ đang hiện).
struct SiriShortcutSettingsSection: View {
    @Environment(\.openURL) private var openURL
    @AppStorage(SiriShortcutTTSSettings.shortcutNameKey) private var shortcutName = SiriShortcutTTSSettings.defaultShortcutName
    @State private var portText = String(SiriShortcutTTSSettings.port)
    /// Tăng khi đổi cổng ⇒ URL dựng lại.
    @State private var urlRevision = 0

    var body: some View {
        Section {
            statusRow
            Button(action: runShortcut) {
                HStack(spacing: 12) {
                    TTSSettingsIconLabel("Chạy phím tắt", icon: .system("play.circle"))
                    Spacer(minLength: 8)
                    TTSSettingsIconLabel.disclosure
                }
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Chạy phím tắt \(shortcutName)")
            nameRow
            copyRow("URL hỏi việc", icon: "arrow.down.circle", value: SiriShortcutTTSSettings.nextURL, message: "Đã chép URL hỏi việc")
                .id("next-\(urlRevision)")
            copyRow("URL gửi tiếng", icon: "arrow.up.circle", value: SiriShortcutTTSSettings.audioURLPrefix, message: "Đã chép URL gửi tiếng")
                .id("audio-\(urlRevision)")
            copyRow("Mã bí mật", icon: "key", value: SiriShortcutTTSSettings.token, message: "Đã chép mã bí mật")
            portRow
            NavigationLink(destination: SiriShortcutGuideView()) {
                TTSSettingsIconLabel("Hướng dẫn tạo phím tắt", icon: .system("list.number"))
            }
        } header: {
            TTSSettingsSectionHeader("Phím tắt", help: Self.helpParagraphs)
        }
    }

    // MARK: - Trạng thái

    private var statusRow: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let line = Self.statusLine(
                server: SiriShortcutHTTPServer.shared.status(),
                shortcut: SiriShortcutJobHub.shared.status(),
                now: context.date
            )
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(line.color.opacity(0.18))
                    Circle().fill(line.color).frame(width: 10, height: 10)
                }
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(line.title)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    Text(line.detail)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 0)
            }
            .frame(height: 40)
            .accessibilityElement(children: .combine)
        }
    }

    private struct StatusLine {
        let title: String
        let detail: String
        let color: Color
    }

    private static func statusLine(
        server: SiriShortcutHTTPServer.Status,
        shortcut: SiriShortcutJobHub.Status,
        now: Date
    ) -> StatusLine {
        guard server.isListening else {
            return StatusLine(
                title: "Máy chủ 127.0.0.1:\(server.port) chưa chạy",
                detail: server.lastError ?? "Đang bật… — đổi cổng nếu cứ báo lỗi",
                color: .orange
            )
        }
        let lastContact = shortcut.lastContact.map { "lần hỏi cuối \(relative($0, now: now))" }
        if shortcut.isConnected {
            return StatusLine(title: "Phím tắt: đang kết nối", detail: lastContact ?? "đang chờ đoạn cần đọc", color: .green)
        }
        return StatusLine(
            title: "Phím tắt: chưa chạy",
            detail: lastContact ?? "chưa hỏi lần nào từ khi mở app",
            color: .secondary
        )
    }

    private static func relative(_ date: Date, now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        if seconds < 60 { return "\(seconds) giây trước" }
        if seconds < 3600 { return "\(seconds / 60) phút trước" }
        return "\(seconds / 3600) giờ trước"
    }

    // MARK: - Hàng

    private var nameRow: some View {
        HStack(spacing: 12) {
            TTSSettingsIconLabel.tile(.system("textformat"))
            Text("Tên phím tắt")
                .lineLimit(1)
            Spacer(minLength: 8)
            TextField(SiriShortcutTTSSettings.defaultShortcutName, text: $shortcutName)
                .multilineTextAlignment(.trailing)
                .foregroundColor(.secondary)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.done)
        }
    }

    private func copyRow(_ title: String, icon: String, value: String, message: String) -> some View {
        HStack(spacing: 12) {
            TTSSettingsIconLabel.tile(.system(icon))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .foregroundColor(.primary)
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

    private var portRow: some View {
        let parsed = Int(portText.trimmingCharacters(in: .whitespaces))
        let isValid = parsed.map { SiriShortcutTTSSettings.portRange.contains($0) } ?? false
        let isChanged = parsed != Int(SiriShortcutTTSSettings.port)
        return HStack(spacing: 12) {
            TTSSettingsIconLabel.tile(.system("number"))
            Text("Cổng")
                .lineLimit(1)
            Spacer(minLength: 8)
            TextField(String(SiriShortcutTTSSettings.defaultPort), text: $portText)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .foregroundColor(isValid || !isChanged ? .secondary : .red)
                .monospacedDigit()
                .frame(maxWidth: 90)
            Button("Đổi") { applyPort(parsed) }
                .buttonStyle(.borderless)
                .disabled(!isValid || !isChanged)
        }
    }

    // MARK: - Hành động

    private func runShortcut() {
        guard let url = SiriShortcutTTSSettings.runShortcutURL else { return }
        AppLogger.shared.log("🗣️ [SiriShortcut] Mở app Phím tắt chạy \"\(shortcutName)\"")
        openURL(url)
    }

    private func applyPort(_ value: Int?) {
        guard let value, SiriShortcutTTSSettings.portRange.contains(value) else { return }
        SiriShortcutTTSSettings.port = UInt16(value)
        portText = String(value)
        urlRevision += 1
        AppLogger.shared.log("🗣️ [SiriShortcut] Đổi cổng ⇒ \(value)")
        SiriShortcutHTTPServer.shared.restartForPortChange()
        ToastManager.shared.show(message: "Đã đổi cổng — sửa lại hai URL trong phím tắt", type: .info)
    }

    // MARK: - Giải thích

    static let helpParagraphs: [LocalizedStringKey] = [
        "**Siri giọng hay**: app Phím tắt tạo tiếng bằng giọng Siri (hành động *Tạo âm thanh nói từ văn bản*), app chỉ phát lại — vẫn tô đoạn, tạm dừng, tua, đổi tốc độ, màn khoá, hẹn giờ như TTS tiện ích.",
        "**Phím tắt phải đang chạy** khi nghe: tự động hoá \"Khi mở LiveContainer\" chạy nó mỗi lần mở app, hoặc bấm **Chạy phím tắt** rồi quay lại app. Chưa chạy ⇒ đọc bằng giọng dự phòng (mục \"Khi giọng online lỗi\"), chưa chọn giọng dự phòng thì dừng đọc.",
        "**URL + mã bí mật**: chỉ app trên máy này gọi được (127.0.0.1); sai mã ⇒ bị từ chối. Đổi cổng thì sửa lại hai URL trong phím tắt.",
        "**Giọng đọc**: chọn trong hành động tạo tiếng của phím tắt. Từ điển phiên âm và \"Phiên âm tiếng Nhật\" dùng chung với trình đọc Siri."
    ]

    /// Hàng "Giọng đọc" của thẻ đầu Cài đặt TTS — giọng nằm trong phím tắt, chạm ⇒ mở phím tắt trong app Phím tắt để sửa.
    struct VoiceRow: View {
        @Environment(\.openURL) private var openURL

        var body: some View {
            TTSVoiceSummaryRow(
                name: "Giọng Siri trong phím tắt",
                detail: "Chạm để mở phím tắt, đổi giọng ở bước tạo tiếng",
                badge: TTSVoiceBadge(title: "Phím tắt", color: TTSVoiceBadge.onlineColor, accessibilityText: "Giọng do app Phím tắt tạo"),
                onTap: {
                    guard let url = SiriShortcutTTSSettings.openShortcutURL else { return }
                    openURL(url)
                }
            )
        }
    }
}

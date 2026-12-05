import SwiftUI

/// Hàng **"Từ điển tiếng Nhật"** của mục Phát âm khi trình đọc là VieNeu (Cài đặt TTS kiểu thẻ, 2026-12-05, mockup anh Bửu
/// duyệt) — **một hàng cao cố định** ở cả hai trạng thái: đã tải ⇒ lối vào `VieNeuJapaneseDictionaryView`, chữ phụ "Đã tải";
/// chưa tải ⇒ chữ phụ cam "Chưa tải" + nút chữ "Tải" cuối hàng (đang tải ⇒ vòng xoay đúng chỗ nút). Thay cặp "cảnh báo + nút
/// tải" chèn thêm hàng của `VieNeuReaderManagementRows` (màn Giọng dự phòng vẫn dùng cặp đó).
struct VieNeuJapaneseDictionaryRow: View {
    @ObservedObject var flags: VieNeuJapaneseFlags
    @State private var isDownloading = false

    init(flags: VieNeuJapaneseFlags) {
        self.flags = flags
    }

    var body: some View {
        if flags.dictionaryDownloaded {
            NavigationLink(destination: VieNeuJapaneseDictionaryView()) {
                HStack(spacing: 12) {
                    label
                    Spacer(minLength: 8)
                    Text("Đã tải")
                        .foregroundColor(.secondary)
                }
            }
        } else {
            HStack(spacing: 12) {
                label
                Spacer(minLength: 8)
                // `.orange` literal có chủ ý: cảnh báo, không theo màu nhấn.
                Text("Chưa tải")
                    .foregroundColor(.orange)
                ZStack {
                    if isDownloading {
                        ProgressView()
                    } else {
                        Button("Tải", action: download)
                            .font(.body.weight(.semibold))
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Tải từ điển tiếng Nhật")
                    }
                }
                .frame(minWidth: 36)
            }
        }
    }

    private var label: some View {
        TTSSettingsIconLabel("Từ điển tiếng Nhật", icon: .system("character.book.closed"))
    }

    private func download() {
        isDownloading = true
        Task {
            await Self.download(flags: flags)
            isDownloading = false
        }
    }

    /// Tải từ điển rồi làm mới cờ "đã tải" (hàng đổi thành lối vào ngay) + toast kết quả. Dùng chung với
    /// `VieNeuReaderManagementRows` (màn Giọng dự phòng).
    @MainActor
    static func download(flags: VieNeuJapaneseFlags) async {
        do {
            try await VieNeuJapaneseDictionary.shared.downloadInitialDictionary()
            flags.refresh()
            ToastManager.shared.show(message: "Tải từ điển tiếng Nhật thành công!", type: .success)
        } catch {
            ToastManager.shared.show(message: "Không thể tải từ điển: \(error.localizedDescription)", type: .error)
        }
    }
}

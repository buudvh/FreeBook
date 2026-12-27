import SwiftData
import SwiftUI

/// Đặt / nhập / đổi mật khẩu mã hoá phim, nhạc trên Drive (sheet kính đo trước). Mọi hàng luôn có mặt; dòng trạng thái giữ chỗ
/// 2 dòng nên báo lỗi không làm sheet nhảy.
struct MediaBackupPasswordSheet: View {
    enum Mode: String, Identifiable {
        case create
        case unlock
        case change

        var id: String { rawValue }

        var title: String {
            switch self {
            case .create: return "Đặt mật khẩu"
            case .unlock: return "Nhập mật khẩu"
            case .change: return "Đổi mật khẩu"
            }
        }

        var hint: String {
            switch self {
            case .create: return "Máy mới hoặc cài lại app thì nhập lại mật khẩu này. Quên thì không mở được file trên Drive."
            case .unlock: return "Mật khẩu đã đặt khi tải phim, nhạc lên Drive lần đầu."
            case .change: return "File đã lên Drive vẫn dùng được, không phải tải lại."
            }
        }
    }

    let mode: Mode
    var onDone: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var password = ""
    @State private var confirmation = ""
    @State private var showsText = false
    @State private var isWorking = false
    @State private var errorText: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassSheetTitleBar(mode.title) {
                Button(showsText ? "Ẩn chữ" : "Hiện chữ") { showsText.toggle() }
                    .headerTextButton()
            }
            field(mode == .unlock ? "Mật khẩu" : "Mật khẩu mới", text: $password)
                .focused($focused)
            if mode != .unlock {
                field("Nhập lại mật khẩu", text: $confirmation)
            }
            Text(statusText)
                .font(.footnote)
                .foregroundStyle(errorText == nil ? Color.secondary : Color.red)
                .lineLimit(2, reservesSpace: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(isWorking ? "Đang xử lý…" : mode.title, action: submit)
                .buttonStyle(.appFilled)
                .disabled(isWorking || !canSubmit)
        }
        .glassSheetContentPadding()
        .onAppear { focused = true }
        .onChange(of: password) { _, _ in errorText = nil }
        .onChange(of: confirmation) { _, _ in errorText = nil }
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        Group {
            if showsText {
                TextField(title, text: text)
            } else {
                SecureField(title, text: text)
            }
        }
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .textContentType(mode == .unlock ? .password : .newPassword)
        .glassSheetCell()
    }

    private var statusText: String {
        if let errorText { return errorText }
        guard mode != .unlock, !password.isEmpty else { return mode.hint }
        if password.count < MediaBackupEnvelope.minimumPasswordLength {
            return "Cần ít nhất \(MediaBackupEnvelope.minimumPasswordLength) ký tự"
        }
        return !confirmation.isEmpty && confirmation != password ? "Hai ô chưa giống nhau" : mode.hint
    }

    private var canSubmit: Bool {
        mode == .unlock
            ? !password.isEmpty
            : password.count >= MediaBackupEnvelope.minimumPasswordLength && password == confirmation
    }

    private func submit() {
        guard canSubmit, !isWorking else { return }
        isWorking = true
        let container = modelContext.container
        let value = password
        Task {
            defer { isWorking = false }
            do {
                let coordinator = MediaBackupCoordinator.shared
                switch mode {
                case .create: try await coordinator.createPassword(value, container: container)
                case .unlock: try await coordinator.unlock(value, container: container)
                case .change: try await coordinator.changePassword(value)
                }
                dismiss()
                onDone()
            } catch {
                errorText = error.localizedDescription
            }
        }
    }
}

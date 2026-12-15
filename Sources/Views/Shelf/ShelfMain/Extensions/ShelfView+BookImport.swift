import SwiftUI
import SwiftData

/// Khối nhập truyện từ file của `ShelfView` (TXT / HTML / EPUB / MOBI–AZW3 / PRC / DOCX / FB2 / PDF):
/// copy file vào thư mục tạm, gọi `BookImportService` bóc tách, phân tích lại theo lựa chọn của người
/// dùng, rồi ghi vào `ChapterStore` + `.bin`.
///
/// Tách khỏi `ShelfView.swift` để file gốc trở lại dưới baseline dòng — phần này độc lập với thân
/// `body` và chỉ đọc/ghi các `@State` của màn Kệ sách (vì vậy chúng phải là `internal`, không
/// `private`). Mọi logic bóc tách nằm ở `Sources/Services/Import/`, đây chỉ là tầng điều phối UI.
extension ShelfView {
    // importLocalBook: Copy file người dùng chọn vào thư mục tạm, bóc tách ở tiến trình nền,
    // sau đó hiện sheet xác nhận trước khi thực sự nhập vào CSDL.
    internal func importLocalBook(from url: URL) {
        // startAccessingSecurityScopedResource: iOS yêu cầu cấp quyền tạm thời để truy cập các tệp tin ngoài sandbox của ứng dụng (ví dụ từ app Files)
        let accessing = url.startAccessingSecurityScopedResource()

        // Giữ đúng đuôi file gốc: `BookImportFormat.detect` ưu tiên đuôi trước khi dò magic bytes.
        let fileExtension = url.pathExtension.isEmpty ? "txt" : url.pathExtension.lowercased()
        let tempFileUrl = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(UUID().uuidString).\(fileExtension)")
        do {
            if FileManager.default.fileExists(atPath: tempFileUrl.path) {
                try FileManager.default.removeItem(at: tempFileUrl)
            }
            // Sao chép tệp gốc vào thư mục tạm thời của ứng dụng để xử lý an toàn
            try FileManager.default.copyItem(at: url, to: tempFileUrl)
            // Ngừng yêu cầu quyền truy cập bảo mật sau khi sao chép xong
            if accessing {
                url.stopAccessingSecurityScopedResource()
            }
        } catch {
            if accessing {
                url.stopAccessingSecurityScopedResource()
            }
            AppLogger.shared.log("❌ Lỗi sao chép file tạm: \(error.localizedDescription)")
            ToastManager.shared.show(message: "Lỗi sao chép file: \(error.localizedDescription)")
            return
        }

        startImportParse(tempFileUrl: tempFileUrl, fileName: url.lastPathComponent, password: nil)
    }

    // startImportParse: Bóc tách file tạm ở tiến trình nền rồi mở sheet xác nhận. Dùng cho cả lần
    // chọn file đầu tiên và lần thử lại sau khi người dùng nhập mật khẩu, nên file tạm chỉ bị xoá
    // khi lỗi **không** phải chuyện thiếu mật khẩu.
    internal func startImportParse(tempFileUrl: URL, fileName: String, password: String?) {
        // Hiện màn hình chờ từ lúc chọn file đến khi phân tích xong
        isParsingImport = true

        // Chạy tiến trình nền để đọc và bóc tách file
        Task.detached(priority: .userInitiated) {
            do {
                let result = try await BookImportService.parse(
                    BookImportService.Request(
                        tempFileUrl: tempFileUrl,
                        fileName: fileName,
                        password: password
                    )
                )

                // Quay lại Main Thread để yêu cầu hiện sheet xác nhận. Giữ wait layer
                // cho đến khi sheet thực sự onAppear để không lộ khoảng trống chuyển tiếp.
                await MainActor.run {
                    self.pendingImport = PendingImport(
                        tempFileUrl: tempFileUrl,
                        fileName: fileName,
                        format: result.format,
                        parsed: result.parsed,
                        autoDecodeID: result.autoDecodeID,
                        matchedRuleIDs: result.matchedRuleIDs,
                        password: password
                    )
                }
            } catch BookImportService.ImportError.passwordRequired {
                await MainActor.run {
                    self.askImportPassword(tempFileUrl: tempFileUrl, fileName: fileName, message: nil)
                }
            } catch BookImportService.ImportError.wrongPassword {
                await MainActor.run {
                    self.askImportPassword(
                        tempFileUrl: tempFileUrl,
                        fileName: fileName,
                        message: "Mật khẩu không đúng, thử lại."
                    )
                }
            } catch {
                try? FileManager.default.removeItem(at: tempFileUrl)
                await MainActor.run {
                    self.isParsingImport = false
                    AppLogger.shared.log("❌ Lỗi xử lý file nhập: \(error.localizedDescription)")
                    ToastManager.shared.show(message: "Lỗi import: \(error.localizedDescription)")
                }
            }
        }
    }

    // askImportPassword: Mở hộp thoại nhập mật khẩu cho tài liệu khoá. Không log mật khẩu.
    internal func askImportPassword(tempFileUrl: URL, fileName: String, message: String?) {
        isParsingImport = false
        importPassword = ""
        pendingPasswordFile = PendingPasswordFile(tempFileUrl: tempFileUrl, fileName: fileName)
        showingPasswordPrompt = true
        if let message {
            ToastManager.shared.show(message: message)
        }
    }

    // submitImportPassword: Thử lại việc bóc tách với mật khẩu người dùng vừa nhập.
    internal func submitImportPassword() {
        guard let pending = pendingPasswordFile else { return }
        let password = importPassword
        pendingPasswordFile = nil
        importPassword = ""
        guard !password.isEmpty else {
            try? FileManager.default.removeItem(at: pending.tempFileUrl)
            return
        }
        startImportParse(tempFileUrl: pending.tempFileUrl, fileName: pending.fileName, password: password)
    }

    // cancelPasswordPrompt: Người dùng bỏ qua tài liệu khoá — xoá file tạm để không rác thư mục tạm.
    internal func cancelPasswordPrompt() {
        if let pending = pendingPasswordFile {
            try? FileManager.default.removeItem(at: pending.tempFileUrl)
        }
        pendingPasswordFile = nil
        importPassword = ""
    }

    // reanalyzeImport: Bóc tách lại file tạm theo bảng mã / quy tắc TOC / cách tách chương
    // người dùng chọn trên sheet. Trả về kết quả mới để sheet cập nhật, `nil` khi thất bại.
    nonisolated internal func reanalyzeImport(
        decodeID: String?,
        ruleIDs: Set<String>,
        structure: BookImportService.StructureMode,
        tempFileUrl: URL,
        fileName: String,
        password: String? = nil
    ) async -> BookImportService.Result? {
        let request = BookImportService.Request(
            tempFileUrl: tempFileUrl,
            fileName: fileName,
            encodingOverride: decodeID.flatMap { TextEncodingOption(rawValue: $0) },
            ruleIDs: ruleIDs,
            structure: structure,
            password: password
        )
        return try? await BookImportService.parse(request)
    }

    // performImport: Thực hiện nhập dữ liệu đã xác nhận vào CSDL dưới dạng một cuốn sách. Việc ghi (tạo sách, mục lục,
    // nội dung `.bin`, tiến độ ở `BookImportProgressCenter`, xoá file tạm) nằm ở `LocalTextBookCommitter` — dùng chung
    // với file tải về từ trình duyệt; ở đây chỉ còn toast + chuyển tab.
    internal func performImport(parsed: ParsedBook, fileName: String, tempFileUrl: URL) {
        self.pendingImport = nil

        Task {
            do {
                let outcome = try await LocalTextBookCommitter.commit(
                    parsed: parsed,
                    fileName: fileName,
                    tempFileUrl: tempFileUrl,
                    in: self.modelContext
                )
                ToastManager.shared.show(message: "Đã nhập thành công: \(outcome.displayTitle)")
                self.selectedTab = .shelf // Chuyển sang Tab Kệ Sách để thấy truyện vừa nhập
            } catch LocalTextBookCommitter.CommitError.createBookFailed {
                ToastManager.shared.show(message: "Lỗi tạo sách local trong CSDL", type: .error)
            } catch {
                ToastManager.shared.show(message: "Lỗi khi lưu dữ liệu truyện nhập")
            }
        }
    }

    // cancelImport: Hủy bỏ việc nhập, xóa file tạm và đóng sheet xác nhận.
    internal func cancelImport() {
        if let pending = pendingImport {
            try? FileManager.default.removeItem(at: pending.tempFileUrl)
        }
        self.pendingImport = nil
    }

    /// Overlay chờ khi đang ghi truyện nhập vào CSDL. Giữ nguyên dáng overlay cũ (vẫn chặn màn Kệ sách — nhập
    /// chạy nền thì người dùng mở/xoá được truyện khi chương chưa ghi xong).
    ///
    /// Là struct **lồng** tự observe `BookImportProgressCenter` để `ShelfView` (đang `@Query` toàn bộ `Book`)
    /// không vẽ lại theo mỗi nhịp tiến độ; lồng trong extension để không thành type chính thứ hai của file.
    struct ImportProgressOverlay: View {
        @ObservedObject private var center = BookImportProgressCenter.shared

        var body: some View {
            if let entry = center.entry {
                // Bọc trong ZStack riêng để card được căn giữa thực sự
                ZStack {
                    Color.black.opacity(0.4)
                        .edgesIgnoringSafeArea(.all)

                    VStack(spacing: 20) {
                        Image(systemName: "square.and.arrow.down.fill")
                            .font(.title2)
                            .foregroundColor(.primary)

                        Text("Đang nhập truyện")
                            .font(.headline)

                        if let fraction = entry.fraction {
                            ProgressView(value: fraction)
                                .progressViewStyle(.linear)
                                .frame(width: 220)
                        } else {
                            ProgressView()
                                .controlSize(.regular)
                        }

                        Text(entry.message)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(30)
                    .background(
                        RoundedRectangle(cornerRadius: 15)
                            .fill(.ultraThinMaterial)
                    )
                    .shadow(color: .black.opacity(0.2), radius: 10, x: 0, y: 4)
                }
                .transition(.opacity)
            }
        }
    }
}

import SwiftData
import SwiftUI

/// Màn "Phim, nhạc trên Drive" (anh Bửu duyệt mockup 2026-12-27): file nhập từ máy, đã mã hoá, mỗi file lên Drive một lần;
/// máy mới thì tải về lại ở đây.
struct MediaBackupView: View {
    private enum Filter: CaseIterable {
        case all
        case notUploaded
        case missing

        func includes(_ entry: MediaBackupEntry) -> Bool {
            switch self {
            case .all: return true
            case .notUploaded: return !entry.pendingUploads.isEmpty
            case .missing: return !entry.missingParts.isEmpty
            }
        }
    }

    @Environment(\.modelContext) private var modelContext
    @ObservedObject private var coordinator = MediaBackupCoordinator.shared
    @ObservedObject private var backup = BackupCoordinator.shared
    @AppStorage(MediaBackupPreferences.autoUploadKey) private var isAutoUploadEnabled = true
    @AppStorage(MediaBackupPreferences.wifiOnlyKey) private var isWifiOnly = true
    @AppStorage(DriveAutoBackupPolicy.enabledKey) private var isDriveAutoBackupEnabled = false

    @State private var filter = Filter.all
    @State private var showingMenu = false
    @State private var menuEntry: MediaBackupEntry?
    @State private var deletingEntry: MediaBackupEntry?
    @State private var passwordMode: MediaBackupPasswordSheet.Mode?
    @State private var reattachRequest: LocalMediaReattacher.Request?

    private var container: ModelContainer { modelContext.container }

    var body: some View {
        List { Group {
            summarySection
            optionsSection
            filesSection
        }.glassSheetRows() }
        .backPageTitle("Phim, nhạc trên Drive")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingMenu = true } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 36, height: 38, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Tuỳ chọn")
            }
        }
        .sideDrawerMenu(isPresented: $showingMenu, title: "Phim, nhạc trên Drive") { screenMenu }
        .sideDrawerMenu(item: $menuEntry, title: { $0.title }) { entry in entryMenu(entry) }
        .glassPremeasuredSheet(item: $passwordMode, key: "Mật khẩu phim nhạc") { MediaBackupPasswordSheet(mode: $0) }
        .confirmationDialog(
            "Xoá “\(deletingEntry?.title ?? "")” khỏi Drive?",
            isPresented: Binding(get: { deletingEntry != nil }, set: { if !$0 { deletingEntry = nil } }),
            titleVisibility: .visible,
            presenting: deletingEntry
        ) { entry in
            Button("Xoá khỏi Drive", role: .destructive) {
                Task { await coordinator.deleteFromDrive(entry, container: container) }
            }
            Button("Huỷ", role: .cancel) {}
        } message: { entry in
            Text(entry.parts.contains(where: \.isLocal)
                ? "File trên máy vẫn giữ nguyên."
                : "Máy này không có file, xoá rồi không lấy lại được.")
        }
        .localMediaReattach($reattachRequest)
        .task {
            await coordinator.rescan(container: container)
            if coordinator.missingCount > 0 { filter = .missing }
            await reload()
        }
    }

    private func reload() async {
        if let error = await coordinator.refresh(container: container) {
            ToastManager.shared.show(message: "Không đọc được Drive: \(error.localizedDescription)", type: .error)
        }
    }

    // MARK: - Thẻ tổng

    private var summarySection: some View {
        Section {
            VStack(spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(summaryTitle)
                        .font(.title3.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 8)
                    Text(summaryDetail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                }
                ProgressView(value: summaryFraction)
                    .progressViewStyle(.linear)
                primaryButton
            }
            .padding(.vertical, 4)
        } header: {
            SectionHelpHeader("Trên Google Drive", paragraphs: [
                "Phim, truyện tranh, nhạc nền và giọng NghiTTS nhập từ máy. File được mã hoá ngay trên máy bằng mật khẩu tự đặt rồi mới tải lên, tên file trên Drive cũng không đọc được.",
                "Mỗi file chỉ tải lên một lần. App phải đang mở khi tải; thoát giữa chừng thì lần sau tải tiếp.",
                "Trên máy mới: khôi phục bản sao lưu trước để có danh sách phim, rồi vào đây tải file về."
            ])
        }
    }

    private var isMissingMode: Bool { coordinator.missingCount > 0 }

    private var summaryTitle: String {
        if !coordinator.hasLoaded { return "Đang kiểm tra…" }
        if isMissingMode { return "\(coordinator.missingCount) file chưa có trên máy" }
        if coordinator.totalCount == 0 { return "Chưa có file nào" }
        return "\(coordinator.uploadedCount)/\(coordinator.totalCount) file đã lên Drive"
    }

    private var summaryDetail: String {
        if isMissingMode { return BackupSizeEstimator.format(coordinator.missingBytes) }
        guard coordinator.totalCount > 0 else { return " " }
        return "\(BackupSizeEstimator.format(coordinator.uploadedBytes)) / \(BackupSizeEstimator.format(coordinator.totalBytes))"
    }

    private var summaryFraction: Double {
        guard coordinator.totalCount > 0 else { return 0 }
        if isMissingMode {
            return Double(coordinator.totalCount - coordinator.missingCount) / Double(coordinator.totalCount)
        }
        return Double(coordinator.uploadedCount) / Double(coordinator.totalCount)
    }

    private var primaryButton: some View {
        let action = primaryAction
        return Button(action: action.run) {
            Label(action.title, systemImage: action.systemImage)
                .lineLimit(1)
        }
        .buttonStyle(.appFilled)
        .disabled(!action.isEnabled)
    }

    private var primaryAction: (title: String, systemImage: String, isEnabled: Bool, run: () -> Void) {
        if coordinator.isTransferring {
            return ("Dừng", "stop.fill", true, { coordinator.cancelTransfers() })
        }
        switch coordinator.gate {
        case .notConfigured:
            return ("Chưa cấu hình Google Drive", "externaldrive", false, {})
        case .signedOut:
            return ("Đăng nhập Google Drive", "person.crop.circle.badge.plus", true, signIn)
        case .unknown:
            return coordinator.isRefreshing
                ? ("Đang đọc Drive…", "arrow.clockwise", false, {})
                : ("Thử lại", "arrow.clockwise", true, retry)
        case .needsNewPassword:
            return ("Đặt mật khẩu", "lock", true, { passwordMode = .create })
        case .needsPassword:
            return ("Nhập mật khẩu", "lock.open", true, { passwordMode = .unlock })
        case .ready:
            if coordinator.downloadableCount > 0 {
                return ("Tải về tất cả", "arrow.down.to.line", true, { coordinator.downloadMissing(container: container) })
            }
            let pending = coordinator.pendingCount
            return pending > 0
                ? ("Tải lên \(pending) file", "icloud.and.arrow.up", true, { coordinator.uploadPending(container: container) })
                : ("Không còn file cần tải", "checkmark", false, {})
        }
    }

    private func retry() {
        Task {
            await reload()
        }
    }

    private func signIn() {
        Task {
            await backup.signInDrive()
            guard backup.isDriveSignedIn else { return }
            await reload()
        }
    }

    // MARK: - Tuỳ chọn

    private var optionsSection: some View {
        Section {
            Toggle(isOn: $isAutoUploadEnabled) {
                toggleLabel("Tự tải file mới lên", detail: isDriveAutoBackupEnabled
                    ? "Theo lịch của Tự động sao lưu" : "Cần bật Tự động sao lưu lên Drive")
            }
            Toggle(isOn: $isWifiOnly) {
                toggleLabel("Chỉ dùng Wi-Fi", detail: "Mất mạng thì lần sau tải tiếp")
            }
        }
    }

    private func toggleLabel(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Danh sách

    private var filesSection: some View {
        let visible = coordinator.entries.filter { filter.includes($0) }
        return Section {
            HStack(spacing: 8) {
                ForEach(Filter.allCases, id: \.self) { filterChip($0) }
            }
            if visible.isEmpty {
                Text(coordinator.hasLoaded ? "Không có mục nào" : "Đang kiểm tra…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            ForEach(visible) { entry in
                MediaBackupRow(
                    entry: entry,
                    active: coordinator.active?.entryId == entry.id ? coordinator.active : nil,
                    onMenu: { menuEntry = entry }
                )
            }
        }
    }

    private func filterChip(_ value: Filter) -> some View {
        let isSelected = value == filter
        let title: String
        switch value {
        case .all: title = "Tất cả \(coordinator.entries.reduce(0) { $0 + $1.parts.count })"
        case .notUploaded: title = "Chưa tải \(coordinator.pendingCount)"
        case .missing: title = "Thiếu file \(coordinator.missingCount)"
        }
        return Button { filter = value } label: {
            Text(title)
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(isSelected ? Color.accentColor : Color.primary.opacity(0.75))
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(
                    isSelected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.07),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Ngăn kéo

    @ViewBuilder
    private var screenMenu: some View {
        SideDrawerActionRow("Làm mới", systemImage: "arrow.clockwise") { Task { await reload() } }
            .disabled(coordinator.isRefreshing)
        SideDrawerActionRow("Đổi mật khẩu", systemImage: "lock.rotation") { passwordMode = .change }
            .disabled(coordinator.gate != .ready || coordinator.isTransferring)
    }

    @ViewBuilder
    private func entryMenu(_ entry: MediaBackupEntry) -> some View {
        let canTransfer = coordinator.gate == .ready && !coordinator.isTransferring
        if !entry.pendingUploads.isEmpty {
            SideDrawerActionRow("Tải lên Drive", systemImage: "icloud.and.arrow.up") {
                coordinator.uploadPending(entryId: entry.id, container: container)
            }
            .disabled(!canTransfer)
        }
        if !entry.downloadableParts.isEmpty {
            SideDrawerActionRow("Tải từ Drive", systemImage: "icloud.and.arrow.down") {
                coordinator.downloadMissing(entryId: entry.id, container: container)
            }
            .disabled(!canTransfer)
        }
        if !entry.missingParts.isEmpty, let request = entry.reattachRequest() {
            SideDrawerActionRow("Chọn lại file", systemImage: "folder") { reattachRequest = request }
        }
        SideDrawerActionRow("Xoá khỏi Drive", systemImage: "trash", role: .destructive) { deletingEntry = entry }
            .disabled(!canTransfer || !entry.parts.contains { $0.remote != nil })
    }
}

extension MediaBackupEntry {
    /// `nil` với nhạc nền và giọng: thêm lại ở màn của chúng.
    func reattachRequest(episodeIndex: Int? = nil) -> LocalMediaReattacher.Request? {
        guard kind == .video || kind == .comic else { return nil }
        let known = parts.compactMap { part in part.remote.map { (part.metadata.part, $0.metadata.sourceBytes) } }
        return LocalMediaReattacher.Request(
            bookId: ownerId, title: title, kind: kind == .video ? .video : .comic, episodeIndex: episodeIndex,
            knownBytes: Dictionary(known, uniquingKeysWith: { first, _ in first })
        )
    }
}

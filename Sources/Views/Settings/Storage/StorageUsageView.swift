import SwiftData
import SwiftUI

/// Màn **Dung lượng** (Cài đặt › Thư Viện, 1.3.728): app đang chiếm bao nhiêu, máy còn trống bao nhiêu, và từng loại
/// dữ liệu xếp lớn → nhỏ (`StorageUsageScanner`). Bốn loại xoá được (cache ảnh truyện tranh, file xuất, nhật ký, báo
/// cáo kiểm tra) có nút "Xoá" kèm hộp xác nhận (`StorageUsageCleaner`); bìa truyện có nút "Dọn" (1.3.762): đếm bìa mồ côi
/// + bìa quá cỡ trước, hộp xác nhận hiện số thật rồi mới dọn (`CoverCleanupCoordinator`). Xoá / dọn xong đo lại. Hàng
/// "Tự động dọn" đầu danh sách mở lịch tự dọn (`StorageAutoCleanupSettingsView`); hàng "Dọn rác" ngay dưới mở
/// `JunkCleanupView`. Loại TTS và "Khác" chạm để bung dòng con (`StorageUsageExpandableRow`); dòng "Bộ đệm hệ thống" của
/// "Khác" có nút "Xoá" riêng (`SystemCacheCleaner`, xoá xong đo lại rồi báo số đã giải phóng).
///
/// Số liệu nằm ở `StorageUsageRepository` (1.3.730): mở màn hiện ngay lần đo gần nhất kèm giờ đo, rồi đo lại ngầm; thoát
/// màn giữa chừng vẫn đo tiếp. Cả cây thư mục có thể hàng chục nghìn file (đoạn HLS, ảnh comic), nên hàng "Dung lượng"
/// ở Cài đặt không hiện số.
struct StorageUsageView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var clearingCategory: StorageUsageCategory? = nil
    @State private var pendingClear: StorageUsageSnapshot.Entry? = nil
    /// Bản đếm bìa đang chờ người dùng xác nhận dọn.
    @State private var pendingCoverTrim: CoverFolderScan? = nil
    /// Số byte của "Bộ đệm hệ thống" đang chờ xác nhận xoá. Lúc xoá thì `clearingCategory == .other`.
    @State private var pendingSystemCacheClear: Int64? = nil
    /// Loại đang bung dòng con (TTS, Khác).
    @State private var expandedCategories: Set<StorageUsageCategory> = []

    /// Màu riêng cho 3 loại lớn nhất (thanh + ô màu của hàng); còn lại xám. Màu cố định, không dùng màu nhấn
    /// (luật `WHITE_TINT_FILL` cấm tô nền đặc bằng `Color.accentColor`).
    private static let highlightColors: [Color] = [.teal, .purple, .orange]
    private static let restColor = Color(UIColor.systemGray3)

    private var repository: StorageUsageRepository { .shared }
    private var snapshot: StorageUsageSnapshot? { repository.snapshot }
    private var isScanning: Bool { repository.isScanning }

    var body: some View {
        List { Group {
            summaryCard
                .bookListPanelRow()
            StorageAutoCleanupRow()
                .bookListPanelRow()
            // Dời từ Cài đặt › Thư viện (1.3.1262) — cùng kiểu dọn theo lịch với hàng trên.
            StaleBookCleanupRow()
                .bookListPanelRow()
            JunkCleanupRow(junkBytes: snapshot?.junkBytes)
                .bookListPanelRow()
            if let snapshot {
                ForEach(Array(snapshot.entries.enumerated()), id: \.element.id) { index, entry in
                    let details = snapshot.details(of: entry.category)
                    if details.isEmpty {
                        row(entry, color: color(at: index))
                            .bookListPanelRow()
                    } else {
                        StorageUsageExpandableRow(
                            entry: entry,
                            color: color(at: index),
                            details: details,
                            isExpanded: expansionBinding(for: entry.category),
                            isClearingSystemCaches: clearingCategory == .other,
                            isClearDisabled: isScanning || clearingCategory != nil,
                            onClearSystemCaches: systemCacheClearAction(for: entry.category)
                        )
                        .bookListPanelRow()
                    }
                }
            }
        }.glassSheetRows() }
        .listStyle(.plain)
        .backPageTitle("Dung lượng")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if isScanning {
                    // Đang đo (kể cả lượt chạy từ lần vào trước): vòng xoay thay cho ↻.
                    ProgressView()
                        .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight, alignment: .trailing)
                        .accessibilityLabel("Đang đo")
                } else {
                    Button {
                        repository.refresh(container: modelContext.container)
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                            .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight, alignment: .trailing)
                    }
                    .disabled(clearingCategory != nil)
                    .accessibilityLabel("Đo lại")
                }
            }
        }
        // Hiện ngay số cũ, đo lại ngầm; lượt đo là của repository nên thoát màn vẫn chạy tiếp.
        .onAppear { repository.refresh(container: modelContext.container) }
        .confirmationDialog(
            pendingClear.map { "Xoá \($0.category.title.lowercased()) (\(StorageUsageSnapshot.format($0.bytes)))?" } ?? "",
            isPresented: Binding(get: { pendingClear != nil }, set: { if !$0 { pendingClear = nil } }),
            titleVisibility: .visible,
            presenting: pendingClear
        ) { entry in
            Button("Xoá", role: .destructive) {
                Task { await clear(entry) }
            }
        } message: { entry in
            Text(entry.category.clearNote)
        }
        .confirmationDialog(
            "Dọn bìa truyện?",
            isPresented: Binding(get: { pendingCoverTrim != nil }, set: { if !$0 { pendingCoverTrim = nil } }),
            titleVisibility: .visible,
            presenting: pendingCoverTrim
        ) { scan in
            Button("Dọn", role: .destructive) {
                Task { await runCoverTrim(scan) }
            }
        } message: { scan in
            Text(coverTrimMessage(scan))
        }
        .confirmationDialog(
            pendingSystemCacheClear.map { "Xoá bộ đệm hệ thống (\(StorageUsageSnapshot.format($0)))?" } ?? "",
            isPresented: Binding(get: { pendingSystemCacheClear != nil }, set: { if !$0 { pendingSystemCacheClear = nil } }),
            titleVisibility: .visible,
            presenting: pendingSystemCacheClear
        ) { _ in
            Button("Xoá", role: .destructive) {
                Task { await clearSystemCaches() }
            }
        } message: { _ in
            Text("Hệ thống và app tự tạo lại khi cần. Lần đầu nạp Tăng tốc Core ML hay mở trang web sau khi xoá sẽ chậm hơn một chút. Không mất dữ liệu, không đăng xuất. Ảnh truyện tranh có nút riêng.")
        }
    }

    // MARK: - Thẻ tổng

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("App đang dùng")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let snapshot {
                Text(StorageUsageSnapshot.format(snapshot.appBytes))
                    .font(.system(size: 28, weight: .bold))
                Text(measuredText(snapshot.measuredAt))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                usageBar(snapshot)
                if let total = snapshot.deviceTotalBytes, let available = snapshot.deviceAvailableBytes {
                    HStack {
                        Text("Máy đã dùng \(StorageUsageSnapshot.format(total - available)) / \(StorageUsageSnapshot.format(total))")
                        Spacer(minLength: 8)
                        Text("Còn trống \(StorageUsageSnapshot.format(available))")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            }
        }
        .padding(.vertical, 4)
    }

    /// Thanh ngang chia theo tỉ lệ từng loại trên tổng app: 3 loại lớn nhất màu riêng, phần còn lại xám.
    private func usageBar(_ snapshot: StorageUsageSnapshot) -> some View {
        GeometryReader { proxy in
            let total = max(Double(snapshot.appBytes), 1)
            HStack(spacing: 0) {
                ForEach(Array(snapshot.entries.prefix(Self.highlightColors.count).enumerated()), id: \.element.id) { index, entry in
                    Rectangle()
                        .fill(Self.highlightColors[index])
                        .frame(width: proxy.size.width * Double(entry.bytes) / total)
                }
                Rectangle().fill(Self.restColor)
            }
        }
        .frame(height: 10)
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }

    // MARK: - Hàng

    private func row(_ entry: StorageUsageSnapshot.Entry, color: Color) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 10, height: 10)
            Text(entry.category.title)
                .font(.subheadline)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(StorageUsageSnapshot.format(entry.bytes))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            if entry.category.isClearable || entry.category.isTrimmable {
                if clearingCategory == entry.category {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Button(entry.category.isTrimmable ? "Dọn" : "Xoá") {
                        if entry.category.isTrimmable {
                            Task { await prepareCoverTrim() }
                        } else {
                            pendingClear = entry
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.red)
                    .buttonStyle(.borderless)
                    .disabled(isScanning || clearingCategory != nil)
                }
            }
        }
    }

    private func color(at index: Int) -> Color {
        index < Self.highlightColors.count ? Self.highlightColors[index] : Self.restColor
    }

    private func expansionBinding(for category: StorageUsageCategory) -> Binding<Bool> {
        Binding(
            get: { expandedCategories.contains(category) },
            set: { isExpanded in
                if isExpanded {
                    expandedCategories.insert(category)
                } else {
                    expandedCategories.remove(category)
                }
            }
        )
    }

    /// "Đo lúc 14:32" (hôm nay) hoặc "Đo lúc 14:32 03/11"; đang đo thì thêm "· đang đo lại".
    private func measuredText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.dateFormat = Calendar.current.isDateInToday(date) ? "HH:mm" : "HH:mm dd/MM"
        let base = "Đo lúc \(formatter.string(from: date))"
        return isScanning ? base + " · đang đo lại" : base
    }

    // MARK: - Xoá

    private func clear(_ entry: StorageUsageSnapshot.Entry) async {
        let category = entry.category
        let before = snapshot?.bytes(of: category) ?? entry.bytes
        clearingCategory = category
        await StorageUsageCleaner.clear(category)
        await repository.refreshAfterChange()
        clearingCategory = nil
        let freed = max(0, before - (snapshot?.bytes(of: category) ?? 0))
        ToastManager.shared.show(
            message: "Đã xoá \(category.title.lowercased()) (\(StorageUsageSnapshot.format(freed)))",
            type: .success,
            recordsInInbox: false
        )
    }

    // MARK: - Xoá bộ đệm hệ thống

    /// Nút "Xoá" của dòng "Bộ đệm hệ thống" — chỉ hàng "Khác" có.
    private func systemCacheClearAction(for category: StorageUsageCategory) -> ((Int64) -> Void)? {
        guard category == .other else { return nil }
        return { bytes in pendingSystemCacheClear = bytes }
    }

    private func systemCacheBytes(in snapshot: StorageUsageSnapshot?) -> Int64 {
        snapshot?.details(of: .other).first { $0.kind == .systemCaches }?.bytes ?? 0
    }

    /// Xoá (hoặc báo lý do không xoá), đo lại, báo số đã giải phóng = trước − sau theo hai lần đo.
    @MainActor
    private func clearSystemCaches() async {
        guard clearingCategory == nil else { return }
        let before = systemCacheBytes(in: snapshot)
        clearingCategory = .other
        if let reason = await SystemCacheCleaner.clear() {
            clearingCategory = nil
            ToastManager.shared.show(message: reason, type: .info, recordsInInbox: false)
            return
        }
        await repository.refreshAfterChange()
        clearingCategory = nil
        let freed = max(0, before - systemCacheBytes(in: snapshot))
        ToastManager.shared.show(
            message: "Đã xoá \(StorageUsageSnapshot.format(freed)) bộ đệm hệ thống.",
            type: .success,
            recordsInInbox: false
        )
    }

    // MARK: - Dọn bìa

    /// Bấm "Dọn": đếm bìa mồ côi + bìa quá cỡ (vòng xoay trên hàng), có việc thì mở hộp xác nhận với số thật.
    @MainActor
    private func prepareCoverTrim() async {
        guard clearingCategory == nil else { return }
        guard !BackupCoordinator.shared.isBusy else {
            ToastManager.shared.show(message: "Đang sao lưu hoặc khôi phục, dọn bìa sau nhé", type: .info, recordsInInbox: false)
            return
        }
        clearingCategory = .covers
        let scan = await CoverCleanupCoordinator.preview(container: modelContext.container, includeOversized: true)
        clearingCategory = nil
        guard let scan else {
            ToastManager.shared.show(message: "Không đọc được thư viện, chưa dọn bìa nào", type: .error, recordsInInbox: false)
            return
        }
        guard !scan.isEmpty else {
            ToastManager.shared.show(message: "Bìa truyện đã gọn", type: .info, recordsInInbox: false)
            return
        }
        pendingCoverTrim = scan
    }

    private func coverTrimMessage(_ scan: CoverFolderScan) -> String {
        var lines: [String] = []
        if scan.orphanCount > 0 {
            lines.append("\(scan.orphanCount) bìa không còn truyện nào · \(StorageUsageSnapshot.format(scan.orphanBytes))")
        }
        if scan.oversizedCount > 0 {
            lines.append("\(scan.oversizedCount) bìa đang dùng lớn quá cỡ (\(StorageUsageSnapshot.format(scan.oversizedBytes))) sẽ thu nhỏ")
        }
        lines.append("Bìa của truyện còn trong thư viện không bị xoá.")
        return lines.joined(separator: "\n")
    }

    @MainActor
    private func runCoverTrim(_ scan: CoverFolderScan) async {
        let before = snapshot?.bytes(of: .covers) ?? 0
        clearingCategory = .covers
        let result = await CoverCleanupCoordinator.run(scan, container: modelContext.container)
        await repository.refreshAfterChange()
        clearingCategory = nil
        guard result != nil else {
            ToastManager.shared.show(message: "Chưa dọn được bìa, thử lại sau", type: .error, recordsInInbox: false)
            return
        }
        let freed = max(0, before - (snapshot?.bytes(of: .covers) ?? 0))
        ToastManager.shared.show(
            message: "Đã dọn bìa truyện (\(StorageUsageSnapshot.format(freed)))",
            type: .success,
            recordsInInbox: false
        )
    }
}

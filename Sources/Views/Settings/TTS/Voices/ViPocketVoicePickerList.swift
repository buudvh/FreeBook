import SwiftUI

/// Danh sách giọng của sheet chọn giọng **ViPocket Việt–Anh**: một giọng cố định duy nhất.
/// Chưa tải ⇒ nút tải model qua `ModelDownloadCenter` (model ~12,3 MB + `sea_g2p.bin` dùng chung
/// với VieNeu nếu máy chưa có); đang tải hiện tiến độ + nút huỷ; đã tải hiện dung lượng + nút xoá
/// model (không xoá `sea_g2p.bin` vì VieNeu dùng chung).
struct ViPocketVoicePickerList: View {
    @ObservedObject private var downloads = ModelDownloadCenter.shared
    @State private var isInstalled = ViPocketModelStore.isInstalled
    @State private var showingDeleteConfirmation = false

    private var entry: ModelDownloadCenter.Entry? {
        downloads.entry(id: ModelDownloadCenter.Target.viPocketModel)
    }

    var body: some View {
        List {
            Section("Giọng ViPocket") {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ViPocketModelStore.voiceName)
                            .font(.body)
                        Text(detailText)
                            .font(.caption)
                            .foregroundStyle(isInstalled ? Color.secondary : Color.orange)
                    }
                    Spacer()
                    if let entry, entry.state.isRunning {
                        if let fraction = entry.fraction {
                            ProgressView(value: fraction)
                                .frame(width: 72)
                        } else {
                            ProgressView()
                        }
                        Button {
                            downloads.cancel(id: ModelDownloadCenter.Target.viPocketModel)
                        } label: {
                            Image(systemName: "stop.circle")
                        }
                        .accessibilityLabel("Huỷ tải model ViPocket")
                    } else if isInstalled {
                        Button {
                            _ = TTSVoicePreviewPlayer.shared.play(.vipocket, key: ViPocketModelStore.voiceID)
                        } label: {
                            Image(systemName: "play.circle")
                        }
                        .accessibilityLabel("Thử giọng ViPocket")
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.accentColor)
                        Button(role: .destructive) {
                            showingDeleteConfirmation = true
                        } label: {
                            Image(systemName: "trash")
                        }
                        .accessibilityLabel("Xoá model ViPocket")
                    } else {
                        Button("Tải") {
                            downloads.startViPocketModel()
                        }
                        .buttonStyle(.appFilled)
                    }
                }
                .padding(.vertical, 4)
            }
            Section {
                Text("ViPocket chạy trên máy với một giọng cố định, đọc tiếng Việt, tiếng Anh và câu trộn. Model nhẹ nên ít nóng máy; chất lượng ngữ điệu truyện dài chưa được kiểm chứng như VieNeu.")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
            }
        }
        .onAppear { isInstalled = ViPocketModelStore.isInstalled }
        .onDisappear { TTSVoicePreviewPlayer.shared.finishSession() }
        .onChange(of: entry?.state) { _, _ in
            isInstalled = ViPocketModelStore.isInstalled
        }
        .confirmationDialog(
            "Xoá model ViPocket?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Xoá model", role: .destructive) {
                ViPocketTTSService.shared.releaseRuntime()
                try? ViPocketModelStore.deleteModel()
                isInstalled = ViPocketModelStore.isInstalled
            }
            Button("Huỷ", role: .cancel) {}
        } message: {
            Text("Chỉ xoá file model ViPocket (12,3 MB). Bộ phiên âm dùng chung với VieNeu vẫn giữ.")
        }
    }

    private var detailText: String {
        if let entry, entry.state.isRunning {
            if entry.isQueued { return "Đang chờ lượt tải khác…" }
            if entry.totalBytes > 0 {
                let done = Double(entry.completedBytes) / 1_048_576
                let total = Double(entry.totalBytes) / 1_048_576
                return String(format: "Đang tải %.1f / %.1f MB", done, total)
            }
            return "Đang tải…"
        }
        if let entry, case .failed(let message) = entry.state {
            return "Tải lỗi: \(message)"
        }
        if isInstalled { return "Đã tải · 12,3 MB · Việt + Anh · 24 kHz" }
        let missingMB = Double(ViPocketModelStore.missingByteCount) / 1_048_576
        return String(format: "Chưa tải · cần tải khoảng %.1f MB", missingMB)
    }
}

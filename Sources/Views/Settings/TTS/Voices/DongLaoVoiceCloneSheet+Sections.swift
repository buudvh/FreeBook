import SwiftUI

/// Khối tiến trình của sheet nhân bản giọng DongLao — tách file để sheet chính dưới trần
/// 400 dòng (khuôn `X+Feature.swift`).
extension DongLaoVoiceCloneSheet {
    // MARK: - Tiến trình
    private var progressSection: some View {
        GlassSheetSection {
            if isSaving {
                HStack(spacing: 10) {
                    ProgressView()
                        .frame(width: 22)
                    Text(downloadTitle)
                        .font(.subheadline)
                        .monospacedDigit()
                }
                .glassSheetCell()
                if encoderEntry?.state.isRunning == true {
                    Button(role: .destructive) {
                        downloads.cancel(id: ModelDownloadCenter.Target.dongLaoEncoder)
                    } label: {
                        Label("Huỷ tải", systemImage: "stop.fill")
                            .glassSheetCell()
                    }
                    .buttonStyle(.borderless)
                }
            }
            if !statusMessage.isEmpty {
                Text(statusMessage)
                    .font(.footnote)
                    .foregroundColor(isError ? .red : .secondary)
                    .glassSheetCell()
            }
        }
    }
    private var downloadTitle: String {
        if let entry = encoderEntry, entry.state.isRunning {
            if entry.isQueued { return "Đang chờ lượt tải khác…" }
            if entry.totalBytes > 0 {
                let percent = Int(Double(entry.completedBytes) / Double(entry.totalBytes) * 100)
                return String(format: "Đang tải gói encoder %d%% · %.0f / %.0f MB",
                              percent, Double(entry.completedBytes) / 1_000_000,
                              Double(entry.totalBytes) / 1_000_000)
            }
            return "Đang tải gói encoder…"
        }
        return "Đang tạo giọng clone…"
    }
}

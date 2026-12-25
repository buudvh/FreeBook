import SwiftUI

/// Các bước AI tra cứu trên máy, hiện dần phía trên câu trả lời (mockup https://claude.ai/artifact/U9viMyBdByhESrX6iEvsWL
/// khung 4).
struct ReaderAIToolStepsView: View {
    let steps: [AIToolStep]
    let isRunning: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(steps) { step in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    icon(step)
                        .frame(width: 16)
                    Text(step.title).foregroundColor(.primary)
                        + Text(step.detail.isEmpty ? "" : ": \(step.detail)").foregroundColor(.secondary)
                }
                .font(.footnote)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(uiColor: .tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private func icon(_ step: AIToolStep) -> some View {
        switch step.status {
        case .running where isRunning:
            ProgressView().controlSize(.mini)
        case .running:
            Image(systemName: "minus").foregroundColor(.secondary)
        case .done:
            Image(systemName: "checkmark").foregroundColor(.green)
        case .failed:
            Image(systemName: "xmark").foregroundColor(.orange)
        }
    }
}

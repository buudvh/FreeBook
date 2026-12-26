import SwiftUI
import Charts

/// Biểu đồ cột chồng của màn Thống kê: đọc (màu nhấn) ở dưới, nghe (cam) ở trên.
struct ReadingStatsChart: View {
    let summary: ReadingStatsSummary
    let period: ReadingStatsSummary.Period

    private static let listenColor = Color.orange

    /// Cột cao nhất chưa tới một giờ thì trục tính bằng phút.
    private var unit: (seconds: Double, name: String) {
        let highest = summary.bars.map { $0.read + $0.listen }.max() ?? 0
        return highest >= 3600 ? (3600, "giờ") : (60, "phút")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 18) {
                legend("Đọc", seconds: summary.read, color: Color.accentColor)
                legend("Nghe", seconds: summary.listen, color: Self.listenColor)
            }
            chart.frame(height: 170)
        }
        .padding(.vertical, 4)
    }

    private var chart: some View {
        let unit = self.unit
        return Chart(summary.bars) { bar in
            BarMark(x: .value("Kỳ", bar.label), y: .value("Đọc", Double(bar.read) / unit.seconds))
                .foregroundStyle(Color.accentColor)
                .accessibilityLabel("\(bar.label), đọc")
                .accessibilityValue(ReadingStatsView.duration(bar.read))
            BarMark(x: .value("Kỳ", bar.label), y: .value("Nghe", Double(bar.listen) / unit.seconds))
                .foregroundStyle(Self.listenColor)
                .accessibilityLabel("\(bar.label), nghe")
                .accessibilityValue(ReadingStatsView.duration(bar.listen))
        }
        .chartXAxis {
            AxisMarks(values: axisLabels) { _ in
                AxisValueLabel()
            }
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let amount = value.as(Double.self) {
                        Text("\(amount.formatted(.number.precision(.fractionLength(0...1)))) \(unit.name)")
                    }
                }
            }
        }
    }

    /// Nhiều cột quá thì chỉ ghi một phần nhãn để chữ không chồng nhau.
    private var axisLabels: [String] {
        let labels = summary.bars.map(\.label)
        if period == .month { return ["1", "5", "10", "15", "20", "25", "30"].filter(labels.contains) }
        let step = max(1, Int((Double(labels.count) / 7).rounded(.up)))
        return labels.enumerated().filter { $0.offset % step == 0 }.map(\.element)
    }

    private func legend(_ name: String, seconds: Int, color: Color) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "square.fill")
                .font(.system(size: 11))
                .foregroundStyle(color)
            Text("\(name) \(ReadingStatsView.duration(seconds))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

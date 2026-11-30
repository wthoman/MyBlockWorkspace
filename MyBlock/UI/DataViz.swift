// The app's data visualisations, built to read at a glance:
//   RangeBar        where one angle sits against the coach-recommended band (optionally then → now)
//   BreakdownBar    how many checks were good / close / need work, as one thin segmented bar
//   ProgressChart   scores over time, earliest start left, latest right, with a 3-start trend line
// Thin marks, 2px lines, hairline grid, text in text colours (never the series colour), status
// colours always paired with an icon or label.

import Charts
import SwiftUI

// MARK: - Status

extension Grade {
    /// Plain word for the grade.
    var word: String {
        switch self {
        case .green: "Looks good"
        case .yellow: "Close"
        case .red: "Needs work"
        case .unknown: "Not measured"
        }
    }

    /// Shape differs by grade, so it never relies on colour alone.
    var icon: String {
        switch self {
        case .green: "checkmark.circle.fill"
        case .yellow: "minus.circle.fill"
        case .red: "exclamationmark.circle.fill"
        case .unknown: "questionmark.circle"
        }
    }
}

/// A small coloured mark beside text-coloured words (legends, keys).
struct KeyDot: View {
    let color: Color
    var size: CGFloat = 8
    var body: some View { Circle().fill(color).frame(width: size, height: size).accessibilityHidden(true) }
}

// MARK: - Range bar

/// A track with the recommended band shaded, the band's ends labelled, and a dot for the value.
/// With `then`, a hollow dot marks the earlier average and a line runs to the current one.
struct RangeBar: View {
    let value: Double?
    let green: ClosedRange<Double>
    let yellow: ClosedRange<Double>
    var grade: Grade = .unknown
    var then: Double?
    var unit = "°"

    private var domain: ClosedRange<Double> {
        let values = [yellow.lowerBound, yellow.upperBound, value, then].compactMap { $0 }
        let lo = values.min()!, hi = values.max()!
        let pad = max(4, (hi - lo) * 0.12)
        return (lo - pad)...(hi + pad)
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let d = domain
            let x: (Double) -> CGFloat = { CGFloat(($0 - d.lowerBound) / (d.upperBound - d.lowerBound)) * w }
            let trackY: CGFloat = 8
            ZStack(alignment: .topLeading) {
                Capsule().fill(Theme.tint).frame(width: w, height: 6).offset(y: trackY - 3)
                // Recommended band.
                Capsule().fill(Theme.gradeGood.opacity(0.28))
                    .frame(width: max(6, x(green.upperBound) - x(green.lowerBound)), height: 6)
                    .offset(x: x(green.lowerBound), y: trackY - 3)
                // Band ends, labelled in text colour.
                bandLabel(green.lowerBound).position(x: x(green.lowerBound), y: trackY + 16)
                bandLabel(green.upperBound).position(x: x(green.upperBound), y: trackY + 16)

                if let then, let value {
                    Path { p in
                        p.move(to: CGPoint(x: x(then), y: trackY))
                        p.addLine(to: CGPoint(x: x(value), y: trackY))
                    }
                    .stroke(Theme.navy.opacity(0.35), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    Circle().strokeBorder(Theme.navy.opacity(0.55), lineWidth: 2)
                        .background(Circle().fill(Theme.card))
                        .frame(width: 12, height: 12)
                        .position(x: x(then), y: trackY)
                }
                if let value {
                    Circle().fill(grade == .unknown ? Theme.navy : grade.color)
                        .frame(width: 12, height: 12)
                        .padding(2)
                        .background(Circle().fill(Theme.card))
                        .position(x: x(value), y: trackY)
                }
            }
        }
        .frame(height: 34)
        .accessibilityHidden(true)
    }

    private func bandLabel(_ v: Double) -> some View {
        Text("\(Int(v.rounded()))\(unit)")
            .font(Theme.Fonts.roboto(.medium, 11, relativeTo: .caption2))
            .foregroundStyle(Theme.textMuted)
            .monospacedDigit()
            .fixedSize()
    }
}

// MARK: - Breakdown bar

/// Good / close / needs work as one thin bar with 2pt gaps, and a key of counts underneath.
struct BreakdownBar: View {
    let metrics: [MetricResult]

    private var parts: [(Grade, Int)] {
        [Grade.green, .yellow, .red, .unknown].map { g in (g, metrics.filter { $0.grade == g }.count) }
            .filter { $0.1 > 0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            GeometryReader { geo in
                let total = max(1, metrics.count)
                let gaps = CGFloat(max(0, parts.count - 1)) * 2
                HStack(spacing: 2) {
                    ForEach(parts, id: \.0) { grade, count in
                        Capsule()
                            .fill(grade == .unknown ? Theme.tint : grade.color)
                            .frame(width: max(4, (geo.size.width - gaps) * CGFloat(count) / CGFloat(total)))
                    }
                }
            }
            .frame(height: 8)
            HStack(spacing: Theme.Space.lg) {
                ForEach(parts, id: \.0) { grade, count in
                    HStack(spacing: 5) {
                        KeyDot(color: grade == .unknown ? Theme.textMuted : grade.color)
                        Text("\(count) \(grade == .green ? "good" : grade == .yellow ? "close" : grade == .red ? "need work" : "not measured")")
                            .font(Theme.Fonts.small).foregroundStyle(Theme.text)
                    }
                    .fixedSize()
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(parts.map { "\($0.1) \($0.0.word.lowercased())" }.joined(separator: ", "))
    }
}

// MARK: - Progress chart

/// Each start's score as a dot, the 3-start average as the line, earliest start on the left.
/// Tap or drag to read one start.
struct ProgressChart: View {
    let points: [StartProgress.Point]
    @State private var selected: Int?

    private var maxIndex: Int { points.map(\.index).max() ?? 1 }

    var body: some View {
        Chart {
            ForEach(points) { p in
                LineMark(x: .value("Start", p.index), y: .value("Trend", p.average),
                         series: .value("Part", p.kind.title))
                    .foregroundStyle(by: .value("Part", p.kind.title))
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)
                PointMark(x: .value("Start", p.index), y: .value("Score", p.percent))
                    .foregroundStyle(by: .value("Part", p.kind.title))
                    .symbolSize(28)
                    .opacity(selected == nil || selected == p.index ? 0.55 : 0.2)
            }
            if let selected, points.contains(where: { $0.index == selected }) {
                RuleMark(x: .value("Start", selected))
                    .foregroundStyle(Theme.navy.opacity(0.25))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(position: .top, alignment: .center, spacing: 6,
                                overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) { tooltip(for: selected) }
            }
        }
        .chartForegroundStyleScale([FrameKind.set.title: Theme.orange, FrameKind.clearance.title: Theme.blue])
        .chartLegend(.hidden)
        .chartYScale(domain: 0...100)
        .chartXScale(domain: 1...max(2, maxIndex))
        .chartYAxis {
            AxisMarks(position: .leading, values: [0, 50, 100]) { v in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1)).foregroundStyle(Theme.hairline)
                AxisValueLabel { Text("\(v.as(Int.self) ?? 0)%").font(Theme.Fonts.roboto(.medium, 11, relativeTo: .caption2)).foregroundStyle(Theme.textMuted) }
            }
        }
        .chartXAxis(.hidden) // "First start" / "Latest" are labelled under the chart
        .chartXSelection(value: $selected)
        .frame(height: 190)
        .padding(.top, 34) // room for the tooltip
        .accessibilityLabel("Scores over time")
        .accessibilityValue(summary)
    }

    @ViewBuilder private func tooltip(for index: Int) -> some View {
        let here = points.filter { $0.index == index }
        if let first = here.first {
            VStack(alignment: .leading, spacing: 4) {
                Text(first.date.repLabel).font(Theme.Fonts.smallBold).foregroundStyle(Theme.text)
                ForEach(here) { p in
                    HStack(spacing: 5) {
                        KeyDot(color: Theme.color(for: p.kind))
                        Text("\(p.kind.shortTitle) \(p.inRange)/\(p.assessed)").font(Theme.Fonts.small).foregroundStyle(Theme.text)
                    }
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))
            .shadow(color: Theme.navy.opacity(0.12), radius: 8, y: 2)
        }
    }

    private var summary: String {
        FrameKind.allCases.map { kind in
            let ps = points.filter { $0.kind == kind }
            guard let first = ps.first, let last = ps.last else { return "" }
            return "\(kind.title): first start \(Int(first.percent))%, latest \(Int(last.percent))%"
        }.joined(separator: ". ")
    }
}

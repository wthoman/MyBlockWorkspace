// Progress over time: each checked start's score, a rolling average for the trend line, a plain
// headline ("Set position up 25 points since your first starts"), and per-measurement
// "then vs now" averages. Pure functions over saved starts; sample starts are left out.

import Foundation

extension Scoring {
    static func spec(for id: MetricID) -> MetricSpec? {
        (set + clearance).first { $0.id == id }
    }
}

enum StartProgress {
    /// One checked start's score for one part of the start.
    struct Point: Identifiable, Equatable {
        let repID: UUID
        let index: Int          // 1 = earliest checked start
        let date: Date
        let kind: FrameKind
        let percent: Double     // checks in range, 0...100
        let inRange: Int
        let assessed: Int
        /// Average of this start and the two before it (the trend line).
        var average: Double
        var id: String { "\(repID)-\(kind.rawValue)" }
    }

    /// Checked, real starts, oldest first.
    static func checkedStarts(_ reps: [Rep]) -> [Rep] {
        reps.filter { $0.isAnalyzed && !$0.isSample }.sorted { $0.date < $1.date }
    }

    static let window = 3

    static func points(_ reps: [Rep], kind: FrameKind) -> [Point] {
        var out: [Point] = []
        for (i, rep) in checkedStarts(reps).enumerated() {
            let s = RepStats.summary(rep, kind)
            guard s.canAssess else { continue }
            out.append(Point(repID: rep.id, index: i + 1, date: rep.date, kind: kind,
                             percent: Double(s.inRange) / Double(s.assessed) * 100,
                             inRange: s.inRange, assessed: s.assessed, average: 0))
        }
        for i in out.indices {
            let slice = out[max(0, i - window + 1)...i]
            out[i].average = slice.map(\.percent).reduce(0, +) / Double(slice.count)
        }
        return out
    }

    /// Average score of the first few starts and of the latest few. Nil until there are enough
    /// starts for both groups (at least four, so the two never overlap).
    static func firstVsLatest(_ points: [Point]) -> (first: Double, latest: Double, group: Int)? {
        guard points.count >= 4 else { return nil }
        let n = min(window, points.count / 2)
        let early = points.prefix(n).map(\.percent).reduce(0, +) / Double(n)
        let recent = points.suffix(n).map(\.percent).reduce(0, +) / Double(n)
        return (early, recent, n)
    }

    /// Change from the first few starts to the latest few, in percentage points.
    static func change(_ points: [Point]) -> Double? {
        firstVsLatest(points).map { $0.latest - $0.first }
    }

    /// "Set position is up 25 points since your first starts."
    static func headline(kind: FrameKind, change: Double?) -> String {
        guard let change else { return "" }
        let points = Int(abs(change).rounded())
        if points < 5 { return "\(kind.title) is holding steady." }
        return change > 0
            ? "\(kind.title) is up \(points) points since your first starts."
            : "\(kind.title) is down \(points) points since your first starts."
    }

    // MARK: Then vs now

    struct MetricChange: Identifiable {
        let id: MetricID
        let label: String
        let kind: FrameKind
        let then: Double
        let now: Double
        let green: ClosedRange<Double>
        let yellow: ClosedRange<Double>
        /// How much closer to the guide range the average moved, degrees (positive = better).
        var improvement: Double { distance(then) - distance(now) }
        var nowInRange: Bool { green.contains(now) }

        private func distance(_ v: Double) -> Double {
            v < green.lowerBound ? green.lowerBound - v : (v > green.upperBound ? v - green.upperBound : 0)
        }
    }

    /// Early vs recent average for every measurement taken in both, most improved first.
    static func metricChanges(_ reps: [Rep]) -> [MetricChange] {
        let starts = checkedStarts(reps)
        guard starts.count >= 4 else { return [] }
        let n = min(window, starts.count / 2)
        let early = Array(starts.prefix(n)), recent = Array(starts.suffix(n))

        func average(_ id: MetricID, kind: FrameKind, in group: [Rep]) -> Double? {
            let values = group.compactMap { $0.frames[kind]?.metrics.first { $0.id == id }?.value }.map(Double.init)
            return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
        }

        var out: [MetricChange] = []
        for kind in FrameKind.allCases {
            for spec in Scoring.specs(for: kind) {
                guard let then = average(spec.id, kind: kind, in: early),
                      let now = average(spec.id, kind: kind, in: recent) else { continue }
                out.append(MetricChange(id: spec.id, label: spec.label, kind: kind, then: then, now: now,
                                        green: spec.green, yellow: spec.yellow))
            }
        }
        return out.sorted { $0.improvement > $1.improvement }
    }
}

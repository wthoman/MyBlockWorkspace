// Picks the one thing to work on next and summarises how much of a frame could be assessed.
// Pure functions only. Missing joints never count against the athlete: they are reported
// as "Couldn't measure", not as a low grade.

import Foundation

struct FrameSummary: Equatable {
    let total: Int
    let assessed: Int
    let inRange: Int

    init(metrics: [MetricResult]) {
        total = metrics.count
        assessed = metrics.filter(\.isAssessed).count
        inRange = metrics.filter { $0.grade == .green }.count
    }

    var canAssess: Bool { assessed > 0 }
    /// Some measurements could be taken, but not all.
    var isPartial: Bool { assessed > 0 && assessed < total }

    /// "4 of 6 checks look good", or "Couldn't measure".
    var headline: String {
        canAssess ? "\(inRange) of \(assessed) checks look good" : "Couldn't measure"
    }

    /// Short line about analysis confidence, nil when everything was measured.
    var confidenceNote: String? {
        if !canAssess { return "Joints weren't clear enough in this frame." }
        if isPartial { return "\(total - assessed) of \(total) couldn't be measured and aren't counted." }
        return nil
    }
}

struct MainCue: Equatable {
    let text: String
    /// Which frame and measurement it comes from, nil for general advice.
    let kind: FrameKind?
    let metric: MetricID?
}

enum Coaching {
    /// One cue for the next rep. Order: set-position issues outside the wider range, then
    /// clearance ones, then set-position near misses, then clearance near misses.
    /// The set position comes first because it's the part the athlete sets up deliberately.
    static func mainCue(set: [MetricResult]?, clearance: [MetricResult]?) -> MainCue {
        let groups: [(FrameKind, [MetricResult])] = [(.set, set ?? []), (.clearance, clearance ?? [])]
        for grade in [Grade.red, .yellow] {
            for (kind, metrics) in groups {
                if let m = metrics.first(where: { $0.grade == grade }) {
                    return MainCue(text: m.cue, kind: kind, metric: m.id)
                }
            }
        }
        let anyAssessed = groups.contains { $0.1.contains(where: \.isAssessed) }
        if !anyAssessed {
            return MainCue(
                text: "Your joints weren't clear enough to measure. Set the phone level and side-on, with your whole body in frame.",
                kind: nil, metric: nil
            )
        }
        return MainCue(text: "Everything measured was inside the guide ranges. Keep this setup and repeat it.",
                       kind: nil, metric: nil)
    }

    /// A plain-language next step to show beside one score, for athletes who don't know what to do
    /// with "3/4": the action from the biggest issue in that frame, or what to keep doing.
    static func nextStep(for metrics: [MetricResult]) -> String {
        guard metrics.contains(where: \.isAssessed) else {
            return "Film side-on with your whole body in view so this can be checked."
        }
        for grade in [Grade.red, .yellow] {
            if let m = metrics.first(where: { $0.grade == grade }) { return action(from: m.cue) }
        }
        return "Everything checked looks good. Keep this setup."
    }

    /// Cues read "What we saw. What to do." Beside a score only the second part is needed.
    static func action(from cue: String) -> String {
        let parts = cue.components(separatedBy: ". ")
        guard parts.count > 1, let last = parts.last, !last.isEmpty else { return cue }
        return last.hasSuffix(".") ? last : last + "."
    }

    /// Plain caption for the frame shown on the feedback screen: what moment it is, in words.
    /// The precise timing (with its ± uncertainty) stays on the optional video screen.
    static func frameCaption(kind: FrameKind, time: Double, gunTime: Double?, adjusted: Bool) -> String {
        let moment: String
        if let gunTime {
            let d = abs(time - gunTime)
            let seconds = String(format: "%.2f", d)
            moment = kind == .set
                ? (time <= gunTime ? "Your set position, \(seconds) s before the gun" : "Your set position, just after the gun")
                : "As your front foot left the block, \(seconds) s after the gun"
        } else {
            moment = kind == .set ? "Your set position" : "As your front foot left the block"
        }
        return adjusted ? "\(moment). You picked this frame." : "\(moment)."
    }

    /// "0.10 s before the start · ±0.05 s" label for a frame time, or nil without a start time.
    static func relativeTimeText(time: Double, gunTime: Double?, uncertainty: Double?) -> String? {
        guard let gunTime else { return nil }
        let d = time - gunTime
        let value = String(format: "%.2f s", abs(d))
        let side = abs(d) < 0.005 ? "At the start" : (d < 0 ? "\(value) before the start" : "\(value) after the start")
        guard let uncertainty else { return side }
        return "\(side) · ±\(String(format: "%.2f", uncertainty)) s"
    }
}

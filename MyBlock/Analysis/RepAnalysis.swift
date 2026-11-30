// Runs the form check on a saved rep: picks the two graded frames, detects the athlete in each
// and saves the result. Used by the feedback screen, which opens straight after recording, and by
// the optional video screen when the athlete adjusts a frame.

import AVFoundation
import Foundation

@MainActor
enum RepAnalysis {
    /// "Set" is graded just before the start signal; the athlete has not reacted yet.
    static let setOffset = -0.1
    /// Typical time from the start signal to the front foot leaving the block.
    static let clearanceOffset = 0.45

    /// Automatic frame estimate: from the start signal for recorded reps, or a guess in the
    /// middle of an imported clip (which the athlete can check in the video screen).
    static func autoTime(_ kind: FrameKind, rep: Rep, duration: Double) -> Double {
        let clamp = { (t: Double) in min(max(0, duration - 0.01), max(0, t)) }
        if let gun = rep.gunTime {
            return clamp(gun + (kind == .set ? setOffset : clearanceOffset))
        }
        return clamp(duration * (kind == .set ? 0.4 : 0.5))
    }

    /// Where to look for the athlete: their tapped blocks for the set frame; for clearance, where
    /// they were in set (they have only moved a step), so someone passing behind isn't picked.
    static func hint(for kind: FrameKind, in rep: Rep) -> SubjectPoint? {
        if kind == .clearance, let center = rep.frames[.set]?.pose?.center { return center }
        return rep.subjectHint
    }

    static func duration(of url: URL) async throws -> Double {
        let d = try await AVURLAsset(url: url).load(.duration).seconds
        guard d.isFinite, d > 0 else { throw CocoaError(.fileReadCorruptFile) }
        return d
    }

    /// Checks already running, so the camera screen and the feedback screen share one.
    private static var running: [UUID: Task<Rep?, Error>] = [:]

    /// Analyses whichever frames are missing (set first, so clearance can follow the same athlete)
    /// and saves after each one. Returns the updated rep. A check already running for the rep is joined.
    @discardableResult
    static func analyzeMissing(_ repID: UUID, store: RepStore? = nil) async throws -> Rep? {
        let store = store ?? .shared
        if let task = running[repID] { return try await task.value }
        let task = Task { try await run(repID, store: store) }
        running[repID] = task
        defer { running[repID] = nil }
        return try await task.value
    }

    private static func run(_ repID: UUID, store: RepStore) async throws -> Rep? {
        guard var rep = store.rep(repID) else { return nil }
        let url = store.videoURL(for: rep)
        let duration = try await duration(of: url)
        for kind in FrameKind.allCases where rep.frames[kind] == nil {
            let (frame, _) = try await FrameAnalyzer.analyze(videoURL: url, time: autoTime(kind, rep: rep, duration: duration),
                                                             kind: kind, adjusted: false, hint: hint(for: kind, in: rep))
            // Merge into the latest copy (a note may have been typed meanwhile); it may also have been deleted.
            guard var current = store.rep(repID) else { return nil }
            current.frames[kind] = frame
            try store.update(current)
            rep = current
        }
        return rep
    }
}

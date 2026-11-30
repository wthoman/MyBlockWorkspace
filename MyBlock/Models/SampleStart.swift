// A sample start, so the athlete can see what feedback looks like before going to the track.
// It uses a short bundled clip and a pre-measured set position and clearance (side-on, facing
// left), is tagged "Sample" in the log, and never counts toward the weekly goal, streak or best.

import Foundation

enum SampleStart {
    enum SampleError: LocalizedError {
        case missingVideo
        var errorDescription: String? { "The sample video is missing from the app." }
    }

    /// Adds a sample start and returns it.
    @MainActor
    @discardableResult
    static func add(to store: RepStore? = nil) throws -> Rep {
        let store = store ?? .shared
        guard let bundled = Bundle.main.url(forResource: "sample-start", withExtension: "mp4") else {
            throw SampleError.missingVideo
        }
        // `add` moves the file in, so hand it a copy.
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent("sample-\(UUID().uuidString).mp4")
        try FileManager.default.copyItem(at: bundled, to: copy)

        var rep = try store.add(videoAt: copy, sessionID: UUID(), origin: .recorded, gunTime: 1.2,
                                gunTimeUncertainty: 0.05, holdSeconds: 2.1)
        rep.isSample = true
        rep.note = "Sample start: delete it any time."
        rep.blockSetup = BlockSetup(front: 1.5, rear: 2.75)
        rep.frames[.set] = RepFrame(kind: .set, time: 1.1, width: 1280, height: 720, pose: pose(setPosition), adjusted: false)
        rep.frames[.clearance] = RepFrame(kind: .clearance, time: 1.65, width: 1280, height: 720, pose: pose(clearance), adjusted: false)
        try store.update(rep)
        return rep
    }

    private static func pose(_ points: [Joint: (Double, Double)]) -> Pose {
        points.mapValues { Landmark(x: $0.0, y: $0.1, confidence: 0.9) }
    }

    /// Set position: hips above the shoulders, front knee near 90°, rear leg fairly straight
    /// (so the sample has something to coach).
    private static let setPosition: [Joint: (Double, Double)] = [
        .nose: (0.30, 0.67), .neck: (0.34, 0.64),
        .leftShoulder: (0.36, 0.64), .rightShoulder: (0.36, 0.64),
        .leftElbow: (0.355, 0.74), .rightElbow: (0.355, 0.74),
        .leftWrist: (0.35, 0.84), .rightWrist: (0.35, 0.84),
        .root: (0.55, 0.56), .leftHip: (0.55, 0.56), .rightHip: (0.55, 0.56),
        .leftKnee: (0.47, 0.70), .rightKnee: (0.60, 0.72),
        .leftAnkle: (0.53, 0.83), .rightAnkle: (0.70, 0.82),
    ]

    /// First push off the block.
    private static let clearance: [Joint: (Double, Double)] = [
        .nose: (0.26, 0.54), .neck: (0.30, 0.54),
        .leftShoulder: (0.32, 0.55), .rightShoulder: (0.32, 0.55),
        .leftElbow: (0.28, 0.64), .rightElbow: (0.38, 0.62),
        .leftWrist: (0.25, 0.70), .rightWrist: (0.42, 0.68),
        .root: (0.48, 0.60), .leftHip: (0.48, 0.60), .rightHip: (0.48, 0.60),
        .leftKnee: (0.40, 0.66), .rightKnee: (0.56, 0.70),
        .leftAnkle: (0.44, 0.82), .rightAnkle: (0.64, 0.82),
    ]
}

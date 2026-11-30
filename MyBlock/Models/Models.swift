import Foundation

/// Body joints reported by Apple Vision's body-pose detector that MyBlock uses.
enum Joint: String, CaseIterable, Hashable, Codable {
    case nose, neck
    case leftShoulder, rightShoulder
    case leftElbow, rightElbow
    case leftWrist, rightWrist
    case root
    case leftHip, rightHip
    case leftKnee, rightKnee
    case leftAnkle, rightAnkle
}

/// One detected joint. `x` and `y` are normalized 0...1 with the origin at the top-left of the image.
struct Landmark: Equatable, Codable {
    var x: Double
    var y: Double
    /// Detector confidence, 0...1.
    var confidence: Double
}

typealias Pose = [Joint: Landmark]

enum Grade: String, Codable {
    case green, yellow, red, unknown
}

enum FrameKind: String, CaseIterable, Identifiable, Hashable, Codable {
    case set, clearance
    var id: String { rawValue }

    var title: String {
        switch self {
        case .set: "Set position"
        case .clearance: "Block clearance"
        }
    }

    var shortTitle: String {
        switch self {
        case .set: "Set"
        case .clearance: "Clearance"
        }
    }
}

struct MetricResult: Identifiable, Equatable {
    let id: MetricID
    let label: String
    /// Measured angle in degrees, or nil when the joints were not visible enough.
    let value: Int?
    let grade: Grade
    /// Human-readable guide range, e.g. "85–105°".
    let target: String
    /// One-line coaching cue for this result.
    let cue: String
    /// Joint where the grade dot is drawn.
    let anchor: Joint

    var isAssessed: Bool { grade != .unknown }
}

/// Sound that fires the start.
enum StartSound: String, Codable, CaseIterable, Identifiable {
    case gun, tone
    var id: String { rawValue }
    var title: String {
        switch self {
        case .gun: "Starting gun"
        case .tone: "Electronic tone"
        }
    }
}

/// Everything the athlete can tune. Stored in UserDefaults by `SettingsStore`.
struct StartSettings: Equatable, Codable {
    /// Seconds between tapping Start and the end of the "get ready" countdown (time to walk to the blocks).
    /// Testers read a long countdown as the start itself, so it's kept short.
    var prepSeconds: Double = 7
    /// Seconds between the marks tone and the set tone (time to settle into the blocks).
    var marksSeconds: Double = 12
    /// Shortest and longest hold between the end of the set tone and the start signal, seconds.
    var holdMinSeconds: Double = 1.8
    var holdMaxSeconds: Double = 2.8
    var startSound: StartSound = .gun
    /// Seconds recorded after the start signal (clearance and first steps).
    var postGunSeconds: Double = 3
    /// Large full-screen state text ("SET", "GO") over the camera preview.
    var largeCues = true
    /// Optional repeated reps. Off by default.
    var repeatEnabled = false
    var repeatCount = 3
    var restSeconds: Double = 90
    /// Practice sessions the athlete aims for each week (shown as a ring on Train).
    var weeklyGoal = 3
    /// Where the pedals are, in foot lengths from the start line. Saved with every start, so the
    /// athlete can see which setup each piece of feedback came from.
    var blocks = BlockSetup()
    /// Bumped when a default changes in a way saved settings should pick up.
    var version = StartSettings.currentVersion

    static let currentVersion = 2
    /// The default get-ready time before version 2.
    static let legacyPrepDefault: Double = 15

    static let prepRange: ClosedRange<Double> = 5...60
    static let marksRange: ClosedRange<Double> = 5...30
    static let holdRange: ClosedRange<Double> = 1.0...4.0
    /// The randomized window is never narrower than this, so the start stays unpredictable.
    static let minHoldSpread = 0.4
    static let postGunRange: ClosedRange<Double> = 2...6
    static let repeatCountRange: ClosedRange<Int> = 2...10
    static let restRange: ClosedRange<Double> = 30...300
    static let weeklyGoalRange: ClosedRange<Int> = 1...7

    init() {}

    /// Decodes leniently so settings saved by an older version keep working.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = StartSettings()
        prepSeconds = try c.decodeIfPresent(Double.self, forKey: .prepSeconds) ?? d.prepSeconds
        marksSeconds = try c.decodeIfPresent(Double.self, forKey: .marksSeconds) ?? d.marksSeconds
        holdMinSeconds = try c.decodeIfPresent(Double.self, forKey: .holdMinSeconds) ?? d.holdMinSeconds
        holdMaxSeconds = try c.decodeIfPresent(Double.self, forKey: .holdMaxSeconds) ?? d.holdMaxSeconds
        startSound = (try? c.decodeIfPresent(StartSound.self, forKey: .startSound)) ?? d.startSound
        postGunSeconds = try c.decodeIfPresent(Double.self, forKey: .postGunSeconds) ?? d.postGunSeconds
        largeCues = try c.decodeIfPresent(Bool.self, forKey: .largeCues) ?? d.largeCues
        repeatEnabled = try c.decodeIfPresent(Bool.self, forKey: .repeatEnabled) ?? d.repeatEnabled
        repeatCount = try c.decodeIfPresent(Int.self, forKey: .repeatCount) ?? d.repeatCount
        restSeconds = try c.decodeIfPresent(Double.self, forKey: .restSeconds) ?? d.restSeconds
        weeklyGoal = try c.decodeIfPresent(Int.self, forKey: .weeklyGoal) ?? d.weeklyGoal
        blocks = (try? c.decodeIfPresent(BlockSetup.self, forKey: .blocks)) ?? d.blocks
        let savedVersion = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        // Version 1 shipped a 15 s get-ready time. Anyone still on that default moves to the new one;
        // a value the athlete chose themselves is kept.
        if savedVersion < 2, prepSeconds == Self.legacyPrepDefault { prepSeconds = d.prepSeconds }
        version = Self.currentVersion
        self = sanitized()
    }

    /// Clamps every value into its allowed range and keeps the hold window valid.
    func sanitized() -> StartSettings {
        var s = self
        func clamp(_ v: Double, _ r: ClosedRange<Double>) -> Double { min(r.upperBound, max(r.lowerBound, v)) }
        s.prepSeconds = clamp(prepSeconds, Self.prepRange)
        s.marksSeconds = clamp(marksSeconds, Self.marksRange)
        s.postGunSeconds = clamp(postGunSeconds, Self.postGunRange)
        s.restSeconds = clamp(restSeconds, Self.restRange)
        s.repeatCount = min(Self.repeatCountRange.upperBound, max(Self.repeatCountRange.lowerBound, repeatCount))
        s.weeklyGoal = min(Self.weeklyGoalRange.upperBound, max(Self.weeklyGoalRange.lowerBound, weeklyGoal))
        s.blocks = blocks.sanitized()
        s.holdMinSeconds = clamp(holdMinSeconds, Self.holdRange.lowerBound...(Self.holdRange.upperBound - Self.minHoldSpread))
        s.holdMaxSeconds = clamp(holdMaxSeconds, (s.holdMinSeconds + Self.minHoldSpread)...Self.holdRange.upperBound)
        return s
    }

    /// Reps in one run of the sequence.
    var repsPerRun: Int { repeatEnabled ? repeatCount : 1 }
}

/// Starting-block pedal positions, in foot lengths from the start line (how sprinters usually set them).
struct BlockSetup: Codable, Equatable {
    var front: Double = 1.5
    var rear: Double = 2.5

    static let frontRange: ClosedRange<Double> = 0.5...4
    static let rearRange: ClosedRange<Double> = 1...6
    static let step = 0.25

    func sanitized() -> BlockSetup {
        var b = self
        b.front = min(Self.frontRange.upperBound, max(Self.frontRange.lowerBound, front))
        b.rear = min(Self.rearRange.upperBound, max(Self.rearRange.lowerBound, rear))
        // The rear pedal is always behind the front one.
        if b.rear < b.front + 0.5 { b.rear = min(Self.rearRange.upperBound, b.front + 0.5) }
        return b
    }

    /// "1.5 / 2.5"
    var short: String { "\(Self.format(front)) / \(Self.format(rear))" }

    static func format(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...2))) }
}

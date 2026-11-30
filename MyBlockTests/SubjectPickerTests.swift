import XCTest
@testable import MyBlock

/// Testers' reps failed when someone walked behind the sprinter and tracking followed the walker.
final class SubjectPickerTests: XCTestCase {
    /// A person as a box of joints: `x`, `y` is the top-left, sized `w` × `h`, all seen at `confidence`.
    private func person(x: Double, y: Double, w: Double, h: Double, confidence: Double = 0.9) -> Pose {
        let joints: [(Joint, Double, Double)] = [
            (.nose, 0.1, 0.0), (.neck, 0.2, 0.1), (.leftShoulder, 0.2, 0.15), (.rightShoulder, 0.25, 0.15),
            (.leftHip, 0.6, 0.4), (.rightHip, 0.62, 0.42), (.leftKnee, 0.4, 0.7), (.rightKnee, 0.8, 0.75),
            (.leftAnkle, 0.55, 1.0), (.rightAnkle, 1.0, 0.95),
        ]
        var pose: Pose = [:]
        for (joint, fx, fy) in joints {
            pose[joint] = Landmark(x: x + fx * w, y: y + fy * h, confidence: confidence)
        }
        return pose
    }

    func testPicksTheAthleteOverAMoreConfidentWalkerBehind() {
        // Athlete in the blocks, near the phone: large. Walker far behind: small but crisp.
        let athlete = person(x: 0.2, y: 0.45, w: 0.5, h: 0.35, confidence: 0.6)
        let walker = person(x: 0.75, y: 0.3, w: 0.08, h: 0.3, confidence: 0.95)
        XCTAssertEqual(SubjectPicker.pick([walker, athlete], hint: nil), athlete)
    }

    func testTappedBlocksWinOverSize() {
        let athlete = person(x: 0.55, y: 0.5, w: 0.3, h: 0.25)
        let closerPasserby = person(x: 0.05, y: 0.2, w: 0.35, h: 0.7)
        XCTAssertEqual(SubjectPicker.pick([closerPasserby, athlete], hint: SubjectPoint(x: 0.7, y: 0.65)), athlete)
    }

    func testAHintFarFromEveryoneFallsBackToSize() {
        let athlete = person(x: 0.2, y: 0.45, w: 0.5, h: 0.35)
        let walker = person(x: 0.8, y: 0.3, w: 0.08, h: 0.3)
        XCTAssertEqual(SubjectPicker.pick([walker, athlete], hint: SubjectPoint(x: 0.02, y: 0.02)), athlete)
    }

    func testClearanceFollowsTheSetPositionAthlete() {
        // In clearance the athlete has moved a step; someone larger has walked in elsewhere.
        let setPose = person(x: 0.3, y: 0.5, w: 0.3, h: 0.3)
        let athleteLater = person(x: 0.26, y: 0.45, w: 0.32, h: 0.35)
        let bigger = person(x: 0.65, y: 0.1, w: 0.3, h: 0.85)
        XCTAssertEqual(SubjectPicker.pick([bigger, athleteLater], hint: setPose.center), athleteLater)
    }

    func testNobodyFoundIsNil() {
        XCTAssertNil(SubjectPicker.pick([], hint: nil))
    }
}

final class NextStepTests: XCTestCase {
    func testNextStepIsTheActionFromTheBiggestIssue() {
        let metrics = [
            MetricResult(id: .frontKnee, label: "Front knee angle", value: 95, grade: .green, target: "85–105°",
                         cue: "Front knee is loaded well.", anchor: .leftKnee),
            MetricResult(id: .rearKnee, label: "Rear knee angle", value: 166, grade: .red, target: "110–136°",
                         cue: "Rear leg is nearly straight, so it cannot push much. Move the rear block forward.", anchor: .rightKnee),
        ]
        XCTAssertEqual(Coaching.nextStep(for: metrics), "Move the rear block forward.")
    }

    func testAllGoodSaysKeepTheSetup() {
        let metrics = [MetricResult(id: .frontKnee, label: "Front knee angle", value: 95, grade: .green, target: "85–105°",
                                    cue: "Front knee is loaded well.", anchor: .leftKnee)]
        XCTAssertTrue(Coaching.nextStep(for: metrics).contains("Keep this setup"))
    }

    func testNothingMeasuredExplainsHowToFilm() {
        let metrics = [MetricResult(id: .frontKnee, label: "Front knee angle", value: nil, grade: .unknown, target: "85–105°",
                                    cue: "", anchor: .leftKnee)]
        XCTAssertTrue(Coaching.nextStep(for: metrics).contains("whole body"))
    }
}

import XCTest
@testable import MyBlock

final class ProgressTests: XCTestCase {
    private let cal = Calendar(identifier: .gregorian)
    private let now = ISO8601DateFormatter().date(from: "2026-11-30T15:00:00Z")!

    private func rep(daysAgo: Double, session: UUID = UUID()) -> Rep {
        Rep(date: now.addingTimeInterval(-daysAgo * 86_400), sessionID: session, source: .recorded,
            videoFileName: "video.mov", gunTime: 1, gunTimeUncertainty: 0.05, holdSeconds: 2)
    }

    func testDayStreakCountsConsecutiveDaysEndingTodayOrYesterday() {
        XCTAssertEqual(RepStats.dayStreak([rep(daysAgo: 0), rep(daysAgo: 1), rep(daysAgo: 2), rep(daysAgo: 4)],
                                          now: now, calendar: cal), 3)
        // Not trained yet today: yesterday's run still counts.
        XCTAssertEqual(RepStats.dayStreak([rep(daysAgo: 1), rep(daysAgo: 2)], now: now, calendar: cal), 2)
        XCTAssertEqual(RepStats.dayStreak([rep(daysAgo: 3)], now: now, calendar: cal), 0)
        XCTAssertEqual(RepStats.dayStreak([], now: now, calendar: cal), 0)
    }

    func testBlockSetupKeepsTheRearPedalBehindTheFront() {
        var b = BlockSetup(front: 3, rear: 2)
        b = b.sanitized()
        XCTAssertGreaterThanOrEqual(b.rear, b.front + 0.5)
        XCTAssertEqual(BlockSetup(front: 99, rear: 99).sanitized().front, BlockSetup.frontRange.upperBound)
        XCTAssertEqual(BlockSetup(front: 1.5, rear: 2.5).short, "1.5 / 2.5")
    }

    func testBlockSetupIsSavedWithAStart() throws {
        var r = rep(daysAgo: 0)
        r.blockSetup = BlockSetup(front: 1.75, rear: 2.75)
        let back = try JSONDecoder.repDecoder.decode(Rep.self, from: JSONEncoder.repEncoder.encode(r))
        XCTAssertEqual(back.blockSetup, r.blockSetup)
    }

    func testSampleStartsDontCountTowardGoalsOrStreaks() {
        var sample = rep(daysAgo: 0)
        sample.isSample = true
        XCTAssertEqual(RepStats.sessionsThisWeek([sample], now: now, calendar: cal), 0)
        XCTAssertEqual(RepStats.startsThisWeek([sample], now: now, calendar: cal), 0)
        XCTAssertEqual(RepStats.dayStreak([sample], now: now, calendar: cal), 0)
        let back = try? JSONDecoder.repDecoder.decode(Rep.self, from: JSONEncoder.repEncoder.encode(sample))
        XCTAssertEqual(back?.isSample, true)
    }

    func testWeeklyGoalIsClamped() {
        var s = StartSettings()
        s.weeklyGoal = 40
        XCTAssertEqual(s.sanitized().weeklyGoal, StartSettings.weeklyGoalRange.upperBound)
    }
}

final class ProgressTrendTests: XCTestCase {
    private func checkedRep(daysAgo: Double, inRange: Int, of total: Int) -> Rep {
        var r = Rep(date: Date().addingTimeInterval(-daysAgo * 86_400), sessionID: UUID(), source: .recorded,
                    videoFileName: "video.mov", gunTime: 1, gunTimeUncertainty: 0.05, holdSeconds: 2)
        // Frames with no pose are "not measured"; points() reads summaries, so build them via a stub pose-free
        // frame and check the arithmetic on the StartProgress.Point level instead.
        r.frames[.set] = RepFrame(kind: .set, time: 1, width: 1280, height: 720, pose: nil, adjusted: false)
        r.frames[.clearance] = RepFrame(kind: .clearance, time: 1.5, width: 1280, height: 720, pose: nil, adjusted: false)
        return r
    }

    private func point(_ i: Int, _ percent: Double) -> StartProgress.Point {
        StartProgress.Point(repID: UUID(), index: i, date: Date(), kind: .set, percent: percent,
                       inRange: 0, assessed: 1, average: 0)
    }

    func testFirstVsLatestComparesTheFirstAndLatestThree() {
        let pts = [20, 40, 30, 50, 70, 80, 90].enumerated().map { point($0.offset + 1, Double($0.element)) }
        let c = StartProgress.firstVsLatest(pts)!
        XCTAssertEqual(c.group, 3)
        XCTAssertEqual(c.first, 30, accuracy: 0.01)   // (20+40+30)/3
        XCTAssertEqual(c.latest, 80, accuracy: 0.01)  // (70+80+90)/3
        XCTAssertNil(StartProgress.firstVsLatest(Array(pts.prefix(3))), "needs at least four starts")
    }

    func testUnmeasuredStartsAreLeftOutOfTheTrend() {
        let reps = (0..<5).map { checkedRep(daysAgo: Double(5 - $0), inRange: 0, of: 6) }
        XCTAssertTrue(StartProgress.points(reps, kind: .set).isEmpty)
        XCTAssertEqual(StartProgress.checkedStarts(reps).count, 5)
    }

    func testMetricChangeRewardsMovingIntoTheRange() {
        let spec = Scoring.spec(for: .rearKnee)!
        let c = StartProgress.MetricChange(id: .rearKnee, label: spec.label, kind: .set, then: 150, now: 128,
                                      green: spec.green, yellow: spec.yellow)
        XCTAssertTrue(c.nowInRange)
        XCTAssertEqual(c.improvement, 14, accuracy: 0.01) // 14° outside the range, now inside
    }
}

import XCTest
import CoreGraphics
@testable import Venus

final class AngleDeltaTests: XCTestCase {
    private let c = CGPoint(x: 100, y: 100)

    func testAQuarterTurnClockwiseIsPlus90() {
        // From the right of the centre to below it (the screen's y axis points down): clockwise.
        XCTAssertEqual(AngleDelta.between(previous: CGPoint(x: 200, y: 100), current: CGPoint(x: 100, y: 200), center: c), 90, accuracy: 1e-6)
    }

    func testAQuarterTurnTheOtherWayIsMinus90() {
        XCTAssertEqual(AngleDelta.between(previous: CGPoint(x: 100, y: 200), current: CGPoint(x: 200, y: 100), center: c), -90, accuracy: 1e-6)
    }

    func testCrossingTheLeftSideDoesNotJumpAFullTurn() {
        // Just above the left side to just below it is a small clockwise-or-not step, never about 340 degrees.
        let up = CGPoint(x: 0, y: 90), down = CGPoint(x: 0, y: 110)
        XCTAssertLessThan(abs(AngleDelta.between(previous: up, current: down, center: c)), 20)
        XCTAssertLessThan(abs(AngleDelta.between(previous: down, current: up, center: c)), 20)
    }

    func testMovingStraightTowardTheCentreIsNoRotation() {
        XCTAssertEqual(AngleDelta.between(previous: CGPoint(x: 200, y: 100), current: CGPoint(x: 150, y: 100), center: c), 0, accuracy: 1e-9)
    }

    func testAFingerOnTheCentreGivesNoRotationAndNoNaN() {
        XCTAssertEqual(AngleDelta.between(previous: c, current: CGPoint(x: 150, y: 100), center: c), 0)
        XCTAssertEqual(AngleDelta.between(previous: CGPoint(x: 150, y: 100), current: c, center: c), 0)
    }

    func testAWholeCircleAddsUpToThreeSixty() {
        var total = 0.0, previous = CGPoint(x: 200, y: 100)
        for step in 1...36 {
            let a = Double(step) * 10 * .pi / 180
            let p = CGPoint(x: 100 + 100 * cos(a), y: 100 + 100 * sin(a))
            total += AngleDelta.between(previous: previous, current: p, center: c); previous = p
        }
        XCTAssertEqual(total, 360, accuracy: 1e-6)
    }
}

final class RollScrubTests: XCTestCase {
    func testStartsWhereTheSongIs() {
        XCTAssertEqual(RollScrub(startSeconds: 42, duration: 200).seconds, 42)
    }

    func testAFullTurnMovesOneSixteenthOfTheSong() {
        var roll = RollScrub(startSeconds: 50, duration: 200)
        roll.rotate(byDegrees: 360)
        XCTAssertEqual(roll.seconds, 50 + 200.0 / 16, accuracy: 1e-6)
    }

    func testTurningTheOtherWayGoesBack() {
        var roll = RollScrub(startSeconds: 50, duration: 200)
        roll.rotate(byDegrees: -180)
        XCTAssertEqual(roll.seconds, 50 - 200.0 / 32, accuracy: 1e-6)
    }

    func testItCannotGoBeforeTheStart() {
        var roll = RollScrub(startSeconds: 5, duration: 200)
        roll.rotate(byDegrees: -3600)
        XCTAssertEqual(roll.seconds, 0)
    }

    func testItCannotGoPastTheLastSecond() {
        var roll = RollScrub(startSeconds: 190, duration: 200)
        roll.rotate(byDegrees: 3600)
        XCTAssertEqual(roll.seconds, 199)
    }

    func testTurningBackStraightAfterHittingTheEndComesBackImmediately() {
        var roll = RollScrub(startSeconds: 190, duration: 200)
        roll.rotate(byDegrees: 3600)               // way past the end
        roll.rotate(byDegrees: -360)               // one turn back
        XCTAssertEqual(roll.seconds, 199 - 200.0 / 16, accuracy: 1e-6)
    }

    func testProgressIsHowFarThroughTheSong() {
        var roll = RollScrub(startSeconds: 100, duration: 200)
        XCTAssertEqual(roll.progress, 0.5, accuracy: 1e-9)
        roll.rotate(byDegrees: -100000)
        XCTAssertEqual(roll.progress, 0)
    }

    func testTurnLengthScalesWithTheSongButStaysComfortable() {
        XCTAssertEqual(RollScrub.secondsPerTurn(duration: 200), 12.5, accuracy: 1e-9)
        XCTAssertEqual(RollScrub.secondsPerTurn(duration: 60), 8)          // short songs: not too twitchy
        XCTAssertEqual(RollScrub.secondsPerTurn(duration: 1000), 30)       // long mixes: not too sluggish
        XCTAssertEqual(RollScrub.secondsPerTurn(duration: .nan), 12)
        XCTAssertEqual(RollScrub.secondsPerTurn(duration: 0), 12)
    }

    func testBrokenInputsDoNothing() {
        var roll = RollScrub(startSeconds: 30, duration: 200)
        roll.rotate(byDegrees: .nan); roll.rotate(byDegrees: .infinity)
        XCTAssertEqual(roll.seconds, 30)
        XCTAssertEqual(RollScrub(startSeconds: .nan, duration: 200).seconds, 0)
        XCTAssertEqual(RollScrub(startSeconds: 10, duration: 0).seconds, 0)
    }
}

final class SpinClockHoldTests: XCTestCase {
    private let t0 = Date(timeIntervalSinceReferenceDate: 9000)

    private func spinUp(_ clock: SpinClock) -> Date {
        var t = t0
        for _ in 0..<240 { t = t.addingTimeInterval(1.0 / 60); _ = clock.angle(at: t, spinning: true) }
        return t
    }

    func testHoldingTheRecordStopsItAtOnce() {
        let clock = SpinClock(); var t = spinUp(clock)
        clock.holding = true
        let before = clock.total
        for _ in 0..<30 { t = t.addingTimeInterval(1.0 / 60); _ = clock.angle(at: t, spinning: true) }
        XCTAssertEqual(clock.total, before, accuracy: 1e-9)
    }

    func testTurningByHandMovesTheRecordExactlyThatFar() {
        let clock = SpinClock(); clock.holding = true
        clock.nudge(37.5); clock.nudge(-10)
        XCTAssertEqual(clock.total, 27.5, accuracy: 1e-9)
    }

    func testLettingGoSpinsBackUpGraduallyFromWhereItWas() {
        let clock = SpinClock(); var t = t0
        clock.holding = true; clock.nudge(100)
        _ = clock.angle(at: t, spinning: true)
        clock.holding = false
        t = t.addingTimeInterval(0.05); _ = clock.angle(at: t, spinning: true)
        XCTAssertGreaterThan(clock.total, 100)
        XCTAssertLessThan(clock.total, 100 + SpinClock.fullSpeed * 0.05)         // easing up, not a jump to full speed
    }

    func testBrokenNudgesAreIgnored() {
        let clock = SpinClock(); clock.nudge(.nan); clock.nudge(.infinity)
        XCTAssertEqual(clock.total, 0)
    }
}

import XCTest
@testable import Venus

final class SpinClockTests: XCTestCase {
    private let t0 = Date(timeIntervalSinceReferenceDate: 1000)

    /// Runs the clock at 60 fps for `seconds` and returns the end time.
    @discardableResult
    private func run(_ clock: SpinClock, from start: Date, seconds: Double, spinning: Bool) -> Date {
        var t = start
        let steps = Int(seconds * 60)
        for _ in 0..<steps { t = t.addingTimeInterval(1.0 / 60); _ = clock.angle(at: t, spinning: spinning) }
        return t
    }

    func testStartsAtRest() {
        let clock = SpinClock()
        XCTAssertEqual(clock.angle(at: t0, spinning: false), 0)
    }

    func testSpinsUpGraduallyNotInstantly() {
        let clock = SpinClock()
        _ = clock.angle(at: t0, spinning: true)
        run(clock, from: t0, seconds: 0.1, spinning: true)
        XCTAssertGreaterThan(clock.total, 0)
        XCTAssertLessThan(clock.total, 72 * 0.1 * 0.8)      // well below full speed (72°/s)
    }

    func testReachesFullSpeed() {
        let clock = SpinClock()
        var t = run(clock, from: t0, seconds: 4, spinning: true)
        let before = clock.total
        t = run(clock, from: t, seconds: 1, spinning: true)
        XCTAssertEqual(clock.total - before, 72, accuracy: 4)
    }

    func testCoastsToAStopInsteadOfFreezingOrSnappingBack() {
        let clock = SpinClock()
        var t = run(clock, from: t0, seconds: 4, spinning: true)
        let atStop = clock.total
        t = run(clock, from: t, seconds: 0.3, spinning: false)
        XCTAssertGreaterThan(clock.total, atStop)            // still turning for a moment
        t = run(clock, from: t, seconds: 3, spinning: false)
        let settled = clock.total
        run(clock, from: t, seconds: 1, spinning: false)
        XCTAssertEqual(clock.total, settled, accuracy: 0.5)  // and then stays put
    }

    func testNeverMovesBackwards() {
        let clock = SpinClock()
        var t = t0, last = 0.0
        for i in 0..<600 {
            t = t.addingTimeInterval(1.0 / 60)
            _ = clock.angle(at: t, spinning: (i / 120) % 2 == 0)
            XCTAssertGreaterThanOrEqual(clock.total, last)
            last = clock.total
        }
    }

    func testLongGapDoesNotJump() {
        let clock = SpinClock()
        run(clock, from: t0, seconds: 4, spinning: true)
        let before = clock.total
        _ = clock.angle(at: t0.addingTimeInterval(500), spinning: true)   // app was suspended
        XCTAssertLessThan(clock.total - before, 72 * 0.2)
    }
}

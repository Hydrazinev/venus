import XCTest
@testable import Venus

final class SwipeNavigationTests: XCTestCase {
    func testSwipeLeftIsNext() {
        XCTAssertEqual(SwipeNavigation.command(for: CGSize(width: -160, height: 10)), .next)
    }

    func testSwipeRightIsPrevious() {
        XCTAssertEqual(SwipeNavigation.command(for: CGSize(width: 160, height: -10)), .previous)
    }

    func testShortSwipeIsIgnored() {
        XCTAssertNil(SwipeNavigation.command(for: CGSize(width: -40, height: 0)))
    }

    func testVerticalSwipeIsIgnored() {
        XCTAssertNil(SwipeNavigation.command(for: CGSize(width: 20, height: 240)))
    }

    func testMostlyVerticalDiagonalIsIgnored() {
        XCTAssertNil(SwipeNavigation.command(for: CGSize(width: -120, height: 200)))
    }

    func testThresholdIsExactlyEightyPoints() {
        XCTAssertNil(SwipeNavigation.command(for: CGSize(width: -79, height: 0)))
        XCTAssertEqual(SwipeNavigation.command(for: CGSize(width: -80, height: 0)), .next)
    }
}

final class FlickOnTheRecordTests: XCTestCase {
    func testAQuickHorizontalFlickAcrossTheRecordChangesSong() {
        XCTAssertEqual(SwipeNavigation.flickCommand(translation: CGSize(width: -200, height: 10), duration: 0.25), .next)
        XCTAssertEqual(SwipeNavigation.flickCommand(translation: CGSize(width: 200, height: -10), duration: 0.25), .previous)
    }

    func testASlowDragIsTurningTheRecordNotAFlick() {
        XCTAssertNil(SwipeNavigation.flickCommand(translation: CGSize(width: -300, height: 20), duration: 1.2))
    }

    func testAShortQuickMoveIsNotEnough() {
        XCTAssertNil(SwipeNavigation.flickCommand(translation: CGSize(width: -40, height: 0), duration: 0.1))
    }

    func testAQuickVerticalMoveIsNotAFlick() {
        XCTAssertNil(SwipeNavigation.flickCommand(translation: CGSize(width: 10, height: 250), duration: 0.2))
    }

    func testTheTimeLimitIsAboutAThirdOfASecond() {
        XCTAssertNotNil(SwipeNavigation.flickCommand(translation: CGSize(width: -150, height: 0), duration: 0.4))
        XCTAssertNil(SwipeNavigation.flickCommand(translation: CGSize(width: -150, height: 0), duration: 0.6))
    }

    func testBrokenTimesAreNotFlicks() {
        XCTAssertNil(SwipeNavigation.flickCommand(translation: CGSize(width: -150, height: 0), duration: .nan))
        XCTAssertNil(SwipeNavigation.flickCommand(translation: CGSize(width: -150, height: 0), duration: -1))
    }
}

final class RollBubbleTests: XCTestCase {
    func testASmallWiggleDoesNotCountAsRolling() {
        var roll = RollScrub(startSeconds: 50, duration: 200)
        XCTAssertFalse(roll.isMoving)
        roll.rotate(byDegrees: 15)                      // about half a second of song
        XCTAssertFalse(roll.isMoving)
    }

    func testRollingFarEnoughCounts() {
        var roll = RollScrub(startSeconds: 50, duration: 200)
        roll.rotate(byDegrees: 120)
        XCTAssertTrue(roll.isMoving)
        roll.rotate(byDegrees: -120)                    // and back where it started
        XCTAssertFalse(roll.isMoving)
    }
}

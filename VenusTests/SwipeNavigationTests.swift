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

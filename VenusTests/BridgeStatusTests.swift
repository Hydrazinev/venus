import XCTest
@testable import Venus

final class BridgeStatusTests: XCTestCase {
    func testSignInVisibleMeansSignedOut() {
        XCTAssertEqual(BridgeStatus.evaluate(["hasBar": true, "signInVisible": true]), .signedOut)
    }

    func testMissingBarMeansUnreadable() {
        XCTAssertEqual(BridgeStatus.evaluate(["hasBar": false, "signInVisible": false]), .unreadable)
        XCTAssertEqual(BridgeStatus.evaluate([:]), .unreadable)
    }

    func testBarPresentAndSignedInMeansReady() {
        XCTAssertEqual(BridgeStatus.evaluate(["hasBar": true, "signInVisible": false]), .ready)
    }

    func testSongFromMediaSessionCountsAsReadableWhenThereIsNoBar() {
        XCTAssertEqual(BridgeStatus.evaluate(["hasBar": false, "source": "media", "signInVisible": false]), .ready)
    }
}

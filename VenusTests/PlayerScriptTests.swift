import XCTest
@testable import Venus

final class PlayerScriptTests: XCTestCase {
    func testPlayClicksPlayPauseButtonOnlyWhenPaused() {
        let js = PlayerScript.javaScript(for: .play)
        XCTAssertTrue(js.contains("#play-pause-button"))
        XCTAssertTrue(js.contains("v.paused"))
    }

    func testPauseClicksPlayPauseButtonOnlyWhenPlaying() {
        let js = PlayerScript.javaScript(for: .pause)
        XCTAssertTrue(js.contains("#play-pause-button"))
        XCTAssertTrue(js.contains("!v.paused"))
    }

    func testNextAndPreviousUseObservedSelectors() {
        XCTAssertTrue(PlayerScript.javaScript(for: .next).contains(".next-button"))
        XCTAssertTrue(PlayerScript.javaScript(for: .previous).contains(".previous-button"))
    }

    func testSeekEmbedsValue() {
        XCTAssertTrue(PlayerScript.javaScript(for: .seek(12.5)).contains("12.5"))
    }

    func testNegativeAndNonFiniteSeekClampToZero() {
        XCTAssertTrue(PlayerScript.javaScript(for: .seek(-4)).contains("currentTime = 0.0"))
        XCTAssertTrue(PlayerScript.javaScript(for: .seek(.nan)).contains("currentTime = 0.0"))
    }

    func testObserverPostsToVenusHandlerAndReadsObservedFields() {
        let js = PlayerScript.stateObserver
        XCTAssertTrue(js.contains("webkit.messageHandlers.venus"))
        XCTAssertTrue(js.contains("ytmusic-player-bar"))
        XCTAssertTrue(js.contains("currentTime"))
    }

    func testKeepAliveScriptMasksPageVisibility() {
        let js = PlayerScript.keepVisible
        XCTAssertTrue(js.contains("visibilityState"))
        XCTAssertTrue(js.contains("visibilitychange"))
    }
}

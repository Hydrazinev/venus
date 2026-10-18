import XCTest
@testable import Venus

final class TurntableStateTests: XCTestCase {
    private func track(playing: Bool) -> NowPlaying {
        NowPlaying(title: "T", artist: "A", artworkURL: nil, position: 1, duration: 100, isPlaying: playing)
    }

    func testDropNeedleReturnsPlay() {
        var s = TurntableState()
        XCTAssertEqual(s.dropNeedle(), .play)
        XCTAssertTrue(s.needleDown)
    }

    func testLiftNeedleReturnsPause() {
        var s = TurntableState(needleDown: true, isSpinning: true)
        XCTAssertEqual(s.liftNeedle(), .pause)
        XCTAssertFalse(s.needleDown)
    }

    func testApplyPlayingSetsSpinningAndNeedleDown() {
        var s = TurntableState()
        s.apply(track(playing: true))
        XCTAssertTrue(s.isSpinning)
        XCTAssertTrue(s.needleDown)
    }

    func testApplyPausedStopsSpinningAndLiftsNeedle() {
        var s = TurntableState(needleDown: true, isSpinning: true)
        s.apply(track(playing: false))
        XCTAssertFalse(s.isSpinning)
        XCTAssertFalse(s.needleDown)
    }

    func testApplyNilStopsSpinning() {
        var s = TurntableState(needleDown: true, isSpinning: true)
        s.apply(nil)
        XCTAssertFalse(s.isSpinning)
        XCTAssertFalse(s.needleDown)
    }

    func testDropNeedleWhenAlreadyDownReturnsNil() {
        var s = TurntableState(needleDown: true, isSpinning: true)
        XCTAssertNil(s.dropNeedle())
    }

    func testLiftNeedleWhenAlreadyUpReturnsNil() {
        var s = TurntableState()
        XCTAssertNil(s.liftNeedle())
    }
}

import XCTest
@testable import Venus

final class TrackDisplayGateTests: XCTestCase {
    private let t0 = Date(timeIntervalSinceReferenceDate: 5000)
    private let artA = URL(string: "https://x/a")!
    private let artB = URL(string: "https://x/b")!

    private func np(_ title: String, art: URL?) -> NowPlaying {
        NowPlaying(title: title, artist: "Artist", artworkURL: art, position: 0, duration: 100, isPlaying: true)
    }

    func testFirstTrackCommitsOnceItsCoverIsReady() {
        var gate = TrackDisplayGate()
        XCTAssertFalse(gate.shouldCommit(np("One", art: artA), artworkReady: false, now: t0))
        XCTAssertTrue(gate.shouldCommit(np("One", art: artA), artworkReady: true, now: t0.addingTimeInterval(0.3)))
    }

    func testUnchangedTrackNeverCommitsAgain() {
        var gate = TrackDisplayGate()
        let one = np("One", art: artA)
        XCTAssertTrue(gate.shouldCommit(one, artworkReady: true, now: t0))
        gate.didCommit(one)
        XCTAssertFalse(gate.shouldCommit(one, artworkReady: true, now: t0.addingTimeInterval(5)))
    }

    func testNewTrackWithStaleCoverUrlWaitsInsteadOfShowingOldCover() {
        var gate = TrackDisplayGate()
        let one = np("One", art: artA); _ = gate.shouldCommit(one, artworkReady: true, now: t0); gate.didCommit(one)
        // Title changed but the page still reports the old cover URL.
        let two = np("Two", art: artA)
        XCTAssertFalse(gate.shouldCommit(two, artworkReady: true, now: t0.addingTimeInterval(10)))
        XCTAssertFalse(gate.shouldCommit(two, artworkReady: true, now: t0.addingTimeInterval(10.3)))
    }

    func testNewTrackCommitsAsSoonAsNewCoverIsReady() {
        var gate = TrackDisplayGate()
        let one = np("One", art: artA); _ = gate.shouldCommit(one, artworkReady: true, now: t0); gate.didCommit(one)
        let two = np("Two", art: artB)
        XCTAssertFalse(gate.shouldCommit(two, artworkReady: false, now: t0.addingTimeInterval(10)))
        XCTAssertTrue(gate.shouldCommit(two, artworkReady: true, now: t0.addingTimeInterval(10.25)))
    }

    func testSameAlbumCoverCommitsAfterShortWait() {
        var gate = TrackDisplayGate()
        let one = np("One", art: artA); _ = gate.shouldCommit(one, artworkReady: true, now: t0); gate.didCommit(one)
        let two = np("Two", art: artA)
        XCTAssertFalse(gate.shouldCommit(two, artworkReady: true, now: t0.addingTimeInterval(10)))
        XCTAssertTrue(gate.shouldCommit(two, artworkReady: true, now: t0.addingTimeInterval(10.6)))
    }

    func testGivesUpWaitingForACoverThatNeverLoads() {
        var gate = TrackDisplayGate()
        let one = np("One", art: artA); _ = gate.shouldCommit(one, artworkReady: true, now: t0); gate.didCommit(one)
        let two = np("Two", art: artB)
        XCTAssertFalse(gate.shouldCommit(two, artworkReady: false, now: t0.addingTimeInterval(10)))
        XCTAssertTrue(gate.shouldCommit(two, artworkReady: false, now: t0.addingTimeInterval(11.6)))
    }

    func testTrackWithoutCoverCommitsAfterShortWait() {
        var gate = TrackDisplayGate()
        let one = np("One", art: artA); _ = gate.shouldCommit(one, artworkReady: true, now: t0); gate.didCommit(one)
        let two = np("Two", art: nil)
        XCTAssertFalse(gate.shouldCommit(two, artworkReady: true, now: t0.addingTimeInterval(10)))
        XCTAssertTrue(gate.shouldCommit(two, artworkReady: true, now: t0.addingTimeInterval(10.6)))
    }

    func testSkippingAgainRestartsTheWait() {
        var gate = TrackDisplayGate()
        let one = np("One", art: artA); _ = gate.shouldCommit(one, artworkReady: true, now: t0); gate.didCommit(one)
        XCTAssertFalse(gate.shouldCommit(np("Two", art: artA), artworkReady: true, now: t0.addingTimeInterval(10)))
        // Before the wait ends, the user skips again.
        XCTAssertFalse(gate.shouldCommit(np("Three", art: artA), artworkReady: true, now: t0.addingTimeInterval(10.4)))
        XCTAssertFalse(gate.shouldCommit(np("Three", art: artA), artworkReady: true, now: t0.addingTimeInterval(10.8)))
        XCTAssertTrue(gate.shouldCommit(np("Three", art: artA), artworkReady: true, now: t0.addingTimeInterval(10.95)))
    }

    func testLateCoverForAnAlreadyShownTrackRefreshesIt() {
        var gate = TrackDisplayGate()
        let one = np("One", art: artA); _ = gate.shouldCommit(one, artworkReady: true, now: t0); gate.didCommit(one)
        let twoStale = np("Two", art: artA)
        XCTAssertFalse(gate.shouldCommit(twoStale, artworkReady: true, now: t0.addingTimeInterval(10)))
        XCTAssertTrue(gate.shouldCommit(twoStale, artworkReady: true, now: t0.addingTimeInterval(10.6)))
        gate.didCommit(twoStale)
        // The real cover shows up after we gave up waiting.
        let twoReal = np("Two", art: artB)
        XCTAssertFalse(gate.shouldCommit(twoReal, artworkReady: false, now: t0.addingTimeInterval(11)))
        XCTAssertTrue(gate.shouldCommit(twoReal, artworkReady: true, now: t0.addingTimeInterval(11.25)))
    }
}

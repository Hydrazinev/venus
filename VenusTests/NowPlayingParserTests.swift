import XCTest
@testable import Venus

final class NowPlayingParserTests: XCTestCase {
    private func payload(
        title: Any = "Track One",
        byline: Any = "Artist A & Artist B • Album X • 2023",
        art: Any = "https://yt3.googleusercontent.com/abc=w60-h60-l90-rj",
        current: Any = 71.8, duration: Any = 195.0, paused: Any = false
    ) -> [String: Any] {
        ["title": title, "byline": byline, "artworkSrc": art,
         "video": ["currentTime": current, "duration": duration, "paused": paused]]
    }

    func testParsesNormalTrack() throws {
        let np = try XCTUnwrap(NowPlayingParser.parse(payload()))
        XCTAssertEqual(np.title, "Track One")
        XCTAssertEqual(np.artist, "Artist A & Artist B")
        XCTAssertEqual(np.position, 71.8, accuracy: 0.001)
        XCTAssertEqual(np.duration, 195, accuracy: 0.001)
        XCTAssertTrue(np.isPlaying)
    }

    func testPausedMapsToNotPlaying() throws {
        let np = try XCTUnwrap(NowPlayingParser.parse(payload(paused: true)))
        XCTAssertFalse(np.isPlaying)
    }

    func testArtworkIsUpscaled() throws {
        let np = try XCTUnwrap(NowPlayingParser.parse(payload()))
        XCTAssertEqual(np.artworkURL?.absoluteString,
                       "https://yt3.googleusercontent.com/abc=w600-h600-l90-rj")
    }

    func testMissingArtworkYieldsNilURL() throws {
        let np = try XCTUnwrap(NowPlayingParser.parse(payload(art: NSNull())))
        XCTAssertNil(np.artworkURL)
    }

    func testMissingTitleReturnsNil() {
        XCTAssertNil(NowPlayingParser.parse(payload(title: "")))
        XCTAssertNil(NowPlayingParser.parse(payload(title: NSNull())))
    }

    func testNonLatinTitlePreserved() throws {
        let np = try XCTUnwrap(NowPlayingParser.parse(payload(title: "तेरे बिना", byline: "अरिजीत सिंह • Album • 2020")))
        XCTAssertEqual(np.title, "तेरे बिना")
        XCTAssertEqual(np.artist, "अरिजीत सिंह")
    }

    func testBylineWithoutSeparatorIsWholeArtist() throws {
        let np = try XCTUnwrap(NowPlayingParser.parse(payload(byline: "Solo Artist")))
        XCTAssertEqual(np.artist, "Solo Artist")
    }

    func testInvalidDurationReturnsNil() {
        XCTAssertNil(NowPlayingParser.parse(payload(duration: Double.nan)))
        XCTAssertNil(NowPlayingParser.parse(payload(duration: 0.0)))
    }

    func testAdFlagReturnsNil() {
        var p = payload(); p["isAd"] = true
        XCTAssertNil(NowPlayingParser.parse(p))
    }

    func testMissingVideoReturnsNil() {
        XCTAssertNil(NowPlayingParser.parse(["title": "Track One"]))
    }
}

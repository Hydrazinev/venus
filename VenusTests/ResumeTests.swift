import XCTest
@testable import Venus

final class ResumePointTests: XCTestCase {
    private func np(position: Double = 75.4, duration: Double = 200, title: String = "Song", artist: String = "Artist",
                    art: URL? = URL(string: "https://yt3.googleusercontent.com/x=w600-h600")) -> NowPlaying {
        NowPlaying(title: title, artist: artist, artworkURL: art, position: position, duration: duration, isPlaying: true)
    }

    func testBuildsFromWhatIsPlaying() throws {
        let p = try XCTUnwrap(ResumePoint.make(from: np(), videoId: "abcDEF12345", listId: "RDAMVMabcDEF12345"))
        XCTAssertEqual(p.videoId, "abcDEF12345")
        XCTAssertEqual(p.listId, "RDAMVMabcDEF12345")
        XCTAssertEqual(p.title, "Song")
        XCTAssertEqual(p.position, 75, accuracy: 0.001)         // whole seconds
        XCTAssertEqual(p.duration, 200)
    }

    func testNoSongIdMeansNothingToRemember() {
        XCTAssertNil(ResumePoint.make(from: np(), videoId: nil, listId: nil))
        XCTAssertNil(ResumePoint.make(from: np(), videoId: "", listId: nil))
    }

    func testUnsafeIdsAreRefused() {
        XCTAssertNil(ResumePoint.make(from: np(), videoId: "abc&evil=1", listId: nil))
        XCTAssertNil(ResumePoint.make(from: np(), videoId: "abc/../x", listId: nil))
        XCTAssertNil(ResumePoint.make(from: np(), videoId: "ok12345", listId: "bad list"))
    }

    func testAnUnknownLengthMeansNothingToRemember() {
        XCTAssertNil(ResumePoint.make(from: np(duration: 0), videoId: "abcDEF12345", listId: nil))
        XCTAssertNil(ResumePoint.make(from: np(duration: .nan), videoId: "abcDEF12345", listId: nil))
    }

    func testNearTheEndRestartsTheSongInsteadOfResumingAtItsLastSeconds() throws {
        XCTAssertEqual(try XCTUnwrap(ResumePoint.make(from: np(position: 195, duration: 200), videoId: "abcDEF12345", listId: nil)).position, 0)
    }

    func testListIsOptional() throws {
        XCTAssertNil(try XCTUnwrap(ResumePoint.make(from: np(), videoId: "abcDEF12345", listId: nil)).listId)
        XCTAssertNil(try XCTUnwrap(ResumePoint.make(from: np(), videoId: "abcDEF12345", listId: "")).listId)
    }

    func testShownAsPausedWithTheSavedSpot() throws {
        let shown = try XCTUnwrap(ResumePoint.make(from: np(), videoId: "abcDEF12345", listId: nil)).asNowPlaying
        XCTAssertFalse(shown.isPlaying)
        XCTAssertEqual(shown.position, 75, accuracy: 0.001)
        XCTAssertEqual(shown.title, "Song")
    }

    // MARK: address to reopen

    func testAddressKeepsTheQueueAndJumpsToTheSavedSecond() throws {
        let p = try XCTUnwrap(ResumePoint.make(from: np(), videoId: "abcDEF12345", listId: "RDAMVMabcDEF12345"))
        XCTAssertEqual(p.url?.absoluteString, "https://music.youtube.com/watch?v=abcDEF12345&list=RDAMVMabcDEF12345&t=75")
    }

    func testAddressWithoutListOrWithAStartOfTheSong() throws {
        let p = try XCTUnwrap(ResumePoint.make(from: np(position: 1.2), videoId: "abcDEF12345", listId: nil))
        XCTAssertEqual(p.url?.absoluteString, "https://music.youtube.com/watch?v=abcDEF12345")
    }

    func testATamperedSavedPointCannotBuildAnAddressToAnotherSite() {
        let evil = ResumePoint(videoId: "x&y=z", listId: nil, title: "t", artist: "a", artworkURL: nil, position: 10, duration: 100)
        XCTAssertNil(evil.url)
    }
}

final class ResumeStoreTests: XCTestCase {
    private func store() -> ResumeStore { ResumeStore(defaults: UserDefaults(suiteName: "venus.resume.tests.\(UUID().uuidString)")!) }
    private let point = ResumePoint(videoId: "abcDEF12345", listId: "RDAMVMabcDEF12345", title: "Song", artist: "Artist",
                                    artworkURL: URL(string: "https://i.ytimg.com/vi/abc/hqdefault.jpg"), position: 42, duration: 200)

    func testNothingSavedGivesNothing() { XCTAssertNil(store().load()) }

    func testSaveThenLoadRoundTrips() {
        let s = store(); s.save(point)
        XCTAssertEqual(s.load(), point)
    }

    func testLaterSaveReplacesEarlier() {
        let s = store(); s.save(point)
        var other = point; other.position = 99
        s.save(other)
        XCTAssertEqual(s.load()?.position, 99)
    }

    func testClearForgetsIt() {
        let s = store(); s.save(point); s.clear()
        XCTAssertNil(s.load())
    }

    func testCorruptDataIsIgnored() {
        let d = UserDefaults(suiteName: "venus.resume.corrupt.\(UUID().uuidString)")!
        d.set(Data([0xDE, 0xAD]), forKey: ResumeStore.key)
        XCTAssertNil(ResumeStore(defaults: d).load())
    }

    func testASavedPointWithAnUnsafeIdIsNotLoaded() {
        let s = store()
        s.save(ResumePoint(videoId: "bad id!", listId: nil, title: "t", artist: "a", artworkURL: nil, position: 1, duration: 100))
        XCTAssertNil(s.load())
    }
}

final class ResumeStepTests: XCTestCase {
    private let target = ResumePoint(videoId: "abcDEF12345", listId: nil, title: "S", artist: "A", artworkURL: nil, position: 120, duration: 200)

    func testWaitsUntilTheRightSongIsLoaded() {
        XCTAssertEqual(ResumeStep.decide(target: target, observedVideoId: "other", position: 0, duration: 180, alreadySeeked: false), .wait)
        XCTAssertEqual(ResumeStep.decide(target: target, observedVideoId: nil, position: 0, duration: 0, alreadySeeked: false), .wait)
        XCTAssertEqual(ResumeStep.decide(target: target, observedVideoId: "abcDEF12345", position: 0, duration: 0, alreadySeeked: false), .wait)
    }

    func testSeeksOnceWhenTheSongStartedFromTheBeginning() {
        XCTAssertEqual(ResumeStep.decide(target: target, observedVideoId: "abcDEF12345", position: 0.4, duration: 200, alreadySeeked: false), .seek(120))
    }

    func testDoesNotKeepSeekingAfterItAlreadyTriedOnce() {
        XCTAssertEqual(ResumeStep.decide(target: target, observedVideoId: "abcDEF12345", position: 0.9, duration: 200, alreadySeeked: true), .wait)
    }

    func testIsDoneOnceTheSongIsNearTheSavedSpot() {
        XCTAssertEqual(ResumeStep.decide(target: target, observedVideoId: "abcDEF12345", position: 119, duration: 200, alreadySeeked: false), .done)
        XCTAssertEqual(ResumeStep.decide(target: target, observedVideoId: "abcDEF12345", position: 122.5, duration: 200, alreadySeeked: true), .done)
    }

    func testNothingToSeekWhenTheSavedSpotIsTheStart() {
        var start = target; start.position = 1
        XCTAssertEqual(ResumeStep.decide(target: start, observedVideoId: "abcDEF12345", position: 0.5, duration: 200, alreadySeeked: false), .done)
    }
}

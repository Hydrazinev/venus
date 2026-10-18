import XCTest
@testable import Venus

final class LibrarySourceTests: XCTestCase {
    private func row(title: Any = "Road Trip", subtitle: Any = "Someone • 7 tracks",
                     href: Any = "playlist?list=PLabc123", img: Any = "https://yt3.googleusercontent.com/x=w226-h226-l90-rj") -> [String: Any] {
        ["title": title, "subtitle": subtitle, "href": href, "img": img]
    }

    func testParsesPlaylistRow() throws {
        let items = LibrarySource.parse([row()], kind: .playlist)
        let item = try XCTUnwrap(items.first)
        XCTAssertEqual(item.id, "PLabc123")
        XCTAssertEqual(item.title, "Road Trip")
        XCTAssertEqual(item.subtitle, "Someone • 7 tracks")
        XCTAssertEqual(item.kind, .playlist)
    }

    func testAutoPlaylistIdParsed() {
        XCTAssertEqual(LibrarySource.parse([row(href: "playlist?list=LM")], kind: .playlist).first?.id, "LM")
    }

    func testNewPlaylistRowIsSkipped() {
        XCTAssertTrue(LibrarySource.parse([row(title: "New playlist", href: "#")], kind: .playlist).isEmpty)
    }

    func testItemWithoutArtworkIsKept() {
        let item = LibrarySource.parse([row(img: NSNull())], kind: .playlist).first
        XCTAssertNotNil(item)
        XCTAssertNil(item?.artworkURL)
    }

    func testArtworkIsUpscaled() {
        let item = LibrarySource.parse([row()], kind: .playlist).first
        XCTAssertEqual(item?.artworkURL?.absoluteString, "https://yt3.googleusercontent.com/x=w512-h512-l90-rj")
    }

    func testMalformedRowsAreSkipped() {
        let rows: [[String: Any]] = [row(title: ""), row(title: NSNull()), row(href: NSNull()), ["junk": 1], row()]
        XCTAssertEqual(LibrarySource.parse(rows, kind: .playlist).count, 1)
    }

    func testEmptyInputGivesEmptyArray() {
        XCTAssertEqual(LibrarySource.parse([], kind: .playlist), [])
    }

    func testDuplicateIdsAreCollapsed() {
        XCTAssertEqual(LibrarySource.parse([row(), row()], kind: .playlist).count, 1)
    }

    func testAlbumRowKeepsBrowseHref() throws {
        let item = try XCTUnwrap(LibrarySource.parse([row(href: "browse/MPREb_xyz")], kind: .album).first)
        XCTAssertEqual(item.id, "MPREb_xyz")
        XCTAssertEqual(item.kind, .album)
    }

    func testPlaylistPlayURLUsesWatchListLink() throws {
        let item = try XCTUnwrap(LibrarySource.parse([row()], kind: .playlist).first)
        XCTAssertEqual(item.playURL.absoluteString, "https://music.youtube.com/watch?list=PLabc123")
    }

    func testAlbumPlayURLOpensBrowsePage() throws {
        let item = try XCTUnwrap(LibrarySource.parse([row(href: "browse/MPREb_xyz")], kind: .album).first)
        XCTAssertEqual(item.playURL.absoluteString, "https://music.youtube.com/browse/MPREb_xyz")
    }
}

final class HomeShelfParsingTests: XCTestCase {
    private func card(_ title: Any = "Song", href: Any, sub: Any = "Artist • 1 crore plays", img: Any = "https://yt3.googleusercontent.com/x=w226-h226") -> [String: Any] {
        ["title": title, "subtitle": sub, "href": href, "img": img]
    }

    func testSongLinkBecomesSongWithRadioPlayURL() throws {
        let shelves = LibrarySource.parseShelves([["title": "Your daily discover", "rows": [card(href: "watch?v=EXAMPLE_ID_01&list=RDAMVMEXAMPLE_ID_01")]]])
        let item = try XCTUnwrap(shelves.first?.items.first)
        XCTAssertEqual(item.kind, .song)
        XCTAssertEqual(item.id, "EXAMPLE_ID_01")
        XCTAssertEqual(item.playURL.absoluteString, "https://music.youtube.com/watch?v=EXAMPLE_ID_01&list=RDAMVMEXAMPLE_ID_01")
    }

    func testPlaylistAndAlbumLinksAreClassified() {
        let shelves = LibrarySource.parseShelves([["title": "Mixed", "rows": [
            card("P", href: "playlist?list=PLabc"), card("A", href: "browse/MPREb_xyz")]]])
        XCTAssertEqual(shelves.first?.items.map(\.kind), [.playlist, .album])
    }

    func testUnknownLinksAndEmptyTitlesAreSkipped() {
        let shelves = LibrarySource.parseShelves([["title": "S", "rows": [
            card(href: "channel/UC123"), card("", href: "watch?v=abc"), card(href: NSNull()), card("Ok", href: "watch?v=okid")]]])
        XCTAssertEqual(shelves.first?.items.map(\.id), ["okid"])
    }

    func testShelvesWithNoPlayableItemsAreDropped() {
        let shelves = LibrarySource.parseShelves([["title": "Empty", "rows": [card(href: "channel/UC1")]], ["title": "None", "rows": []]])
        XCTAssertTrue(shelves.isEmpty)
    }

    func testMissingShelfTitleGetsDefault() {
        let shelves = LibrarySource.parseShelves([["title": NSNull(), "rows": [card(href: "watch?v=abc")]]])
        XCTAssertEqual(shelves.first?.title, "Recommended")
    }

    func testDuplicateSongsWithinAShelfAreCollapsed() {
        let shelves = LibrarySource.parseShelves([["title": "S", "rows": [card(href: "watch?v=dup"), card(href: "watch?v=dup&list=RDx")]]])
        XCTAssertEqual(shelves.first?.items.count, 1)
    }

    func testShelfOrderIsPreserved() {
        let shelves = LibrarySource.parseShelves([
            ["title": "First", "rows": [card(href: "watch?v=a")]], ["title": "Second", "rows": [card(href: "watch?v=b")]]])
        XCTAssertEqual(shelves.map(\.title), ["First", "Second"])
    }

    func testMalformedShelfEntriesAreIgnored() {
        XCTAssertTrue(LibrarySource.parseShelves([["junk": 1], ["title": "S"]]).isEmpty)
    }
}

final class SearchSupportTests: XCTestCase {
    func testSearchURLEncodesQuery() throws {
        let url = try XCTUnwrap(MusicURL.search("tum hi ho & more"))
        XCTAssertEqual(url.absoluteString, "https://music.youtube.com/search?q=tum%20hi%20ho%20%26%20more")
    }

    func testSearchQueryIsTrimmed() throws {
        XCTAssertEqual(MusicURL.search("  love  ")?.absoluteString, "https://music.youtube.com/search?q=love")
    }

    func testEmptyOrBlankQueryGivesNoURL() {
        XCTAssertNil(MusicURL.search(""))
        XCTAssertNil(MusicURL.search("   \n "))
    }

    func testNonLatinQueryIsEncoded() throws {
        let url = try XCTUnwrap(MusicURL.search("तेरे"))
        XCTAssertTrue(url.absoluteString.hasPrefix("https://music.youtube.com/search?q=%"))
    }

    func testSubtitleWhitespaceIsCollapsed() throws {
        let messy = "Another Artist • Love you • 3:47\n      \n    \n      \n        5.2 lakh"
        let shelves = LibrarySource.parseShelves([["title": "Songs", "rows": [
            ["title": "Love you", "subtitle": messy, "href": "watch?v=EXAMPLE_ID_02", "img": NSNull()]]]])
        XCTAssertEqual(shelves.first?.items.first?.subtitle, "Another Artist • Love you • 3:47 5.2 lakh")
    }
}

final class CoverURLTests: XCTestCase {
    private func card(href: String, img: Any) -> [String: Any] {
        ["title": "T", "subtitle": "S", "href": href, "img": img]
    }
    private func item(href: String, img: Any) -> Venus.LibraryItem {
        LibrarySource.parseShelves([["title": "Shelf", "rows": [card(href: href, img: img)]]]).first!.items.first!
    }

    func testLazyPlaceholderGifIsNotACover() {
        let gif = "data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALA"
        XCTAssertNil(item(href: "watch?v=abc", img: gif).artworkURL)
    }

    func testGstaticPlaceholderIsNotACover() {
        let ph = "https://www.gstatic.com/youtube/media/ytm/images/pbg/liked-music-@576.png"
        XCTAssertNotNil(item(href: "playlist?list=LM", img: ph).artworkURL)   // real artwork for the auto playlist
    }

    func testSongWithoutCoverFallsBackToVideoThumbnail() {
        let song = item(href: "watch?v=EXAMPLE_ID_01", img: NSNull())
        XCTAssertEqual(song.coverURLs.first?.absoluteString, "https://i.ytimg.com/vi/EXAMPLE_ID_01/maxresdefault.jpg")
        XCTAssertEqual(song.coverURLs.last?.absoluteString, "https://i.ytimg.com/vi/EXAMPLE_ID_01/hqdefault.jpg")
    }

    func testSongWithRealCoverPrefersIt() {
        let song = item(href: "watch?v=abc", img: "https://yt3.googleusercontent.com/x=w226-h226")
        XCTAssertEqual(song.coverURLs.first, song.artworkURL)
        XCTAssertEqual(song.coverURLs.count, 3)       // cover, then the two thumbnails as backups
    }

    func testPlaylistWithoutCoverHasNoBackup() {
        XCTAssertTrue(item(href: "playlist?list=PLabc", img: NSNull()).coverURLs.isEmpty)
    }
}

final class AlbumDetailParsingTests: XCTestCase {
    private func row(_ title: Any = "Track", index: Any = "1", secondary: Any = "Artist 1.4 crore plays",
                     duration: Any = "5:09", href: Any = "watch?v=VID1&list=OLAK5uy_abc") -> [String: Any] {
        ["index": index, "title": title, "subtitle": secondary, "duration": duration, "href": href]
    }
    private func raw(rows: [[String: Any]], title: Any = "An Album", cover: Any = "https://lh3.googleusercontent.com/x=w544-h544-l90-rj") -> [String: Any] {
        ["title": title, "cover": cover, "rows": rows]
    }

    func testParsesHeaderAndTracks() throws {
        let detail = try XCTUnwrap(LibrarySource.parseDetail(raw(rows: [row()])))
        XCTAssertEqual(detail.title, "An Album")
        XCTAssertEqual(detail.coverURL?.absoluteString, "https://lh3.googleusercontent.com/x=w600-h600-l90-rj")
        let track = try XCTUnwrap(detail.tracks.first)
        XCTAssertEqual(track.id, "VID1")
        XCTAssertEqual(track.number, "1")
        XCTAssertEqual(track.title, "Track")
        XCTAssertEqual(track.duration, "5:09")
    }

    func testPlayURLKeepsAlbumQueue() throws {
        let track = try XCTUnwrap(LibrarySource.parseDetail(raw(rows: [row()]))?.tracks.first)
        XCTAssertEqual(track.playURL.absoluteString, "https://music.youtube.com/watch?v=VID1&list=OLAK5uy_abc")
    }

    func testPlayURLWithoutListIsJustTheSong() throws {
        let track = try XCTUnwrap(LibrarySource.parseDetail(raw(rows: [row(href: "watch?v=VID9")]))?.tracks.first)
        XCTAssertEqual(track.playURL.absoluteString, "https://music.youtube.com/watch?v=VID9")
    }

    func testRowsWithoutAPlayableLinkOrTitleAreSkipped() {
        let rows = [row(href: "channel/UC1"), row(href: NSNull()), row(""), row(NSNull()), row("Good", href: "watch?v=GOOD")]
        XCTAssertEqual(LibrarySource.parseDetail(raw(rows: rows))?.tracks.map(\.id), ["GOOD"])
    }

    func testNoPlayableTracksGivesNil() {
        XCTAssertNil(LibrarySource.parseDetail(raw(rows: [])))
        XCTAssertNil(LibrarySource.parseDetail(["title": "x"]))
    }

    func testTrackOrderAndDuplicatesHandled() throws {
        let rows = [row("A", href: "watch?v=A1"), row("B", href: "watch?v=B1"), row("A again", href: "watch?v=A1")]
        XCTAssertEqual(try XCTUnwrap(LibrarySource.parseDetail(raw(rows: rows))).tracks.map(\.id), ["A1", "B1"])
    }

    func testMissingHeaderFieldsAreTolerated() throws {
        let detail = try XCTUnwrap(LibrarySource.parseDetail(raw(rows: [row()], title: NSNull(), cover: NSNull())))
        XCTAssertEqual(detail.title, "")
        XCTAssertNil(detail.coverURL)
    }

    func testSubtitleWhitespaceCollapsed() throws {
        let track = try XCTUnwrap(LibrarySource.parseDetail(raw(rows: [row(secondary: "Some Artist\n   122 crore plays")]))?.tracks.first)
        XCTAssertEqual(track.subtitle, "Some Artist 122 crore plays")
    }
}

import XCTest
@testable import Venus

final class ShelfCacheTests: XCTestCase {
    private var cache: ShelfCache!

    override func setUp() {
        cache = ShelfCache(defaults: UserDefaults(suiteName: "venus.cache.tests.\(UUID().uuidString)")!)
    }

    private func item(_ id: String, kind: Venus.LibraryItem.Kind = .song) -> Venus.LibraryItem {
        Venus.LibraryItem(id: id, title: "Title \(id)", subtitle: "Artist • 1 crore plays",
                          artworkURL: URL(string: "https://yt3.googleusercontent.com/\(id)=w512-h512"), kind: kind)
    }

    func testNothingSavedGivesNoShelves() {
        XCTAssertEqual(cache.load(), [])
    }

    func testSaveThenLoadRoundTripsEveryField() {
        let shelves = [HomeShelf(title: "Your daily discover", items: [item("a"), item("b", kind: .album), item("c", kind: .playlist)])]
        cache.save(shelves)
        XCTAssertEqual(cache.load(), shelves)
    }

    func testShelfOrderIsKept() {
        let shelves = [HomeShelf(title: "One", items: [item("a")]), HomeShelf(title: "Two", items: [item("b")])]
        cache.save(shelves)
        XCTAssertEqual(cache.load().map(\.title), ["One", "Two"])
    }

    func testEmptyResultNeverReplacesAGoodSavedList() {
        let good = [HomeShelf(title: "One", items: [item("a")])]
        cache.save(good)
        cache.save([])                                    // a failed or empty refresh
        XCTAssertEqual(cache.load(), good)
    }

    func testLaterSaveReplacesEarlier() {
        cache.save([HomeShelf(title: "Old", items: [item("a")])])
        cache.save([HomeShelf(title: "New", items: [item("b")])])
        XCTAssertEqual(cache.load().map(\.title), ["New"])
    }

    func testCorruptDataIsIgnored() {
        let defaults = UserDefaults(suiteName: "venus.cache.corrupt.\(UUID().uuidString)")!
        defaults.set(Data([0xFF, 0x00, 0x13]), forKey: ShelfCache.key)
        XCTAssertEqual(ShelfCache(defaults: defaults).load(), [])
    }

    func testOnlyAReasonableNumberOfShelvesAreKept() {
        let many = (0..<40).map { HomeShelf(title: "Shelf \($0)", items: [item("id\($0)")]) }
        cache.save(many)
        XCTAssertLessThanOrEqual(cache.load().count, ShelfCache.maxShelves)
        XCTAssertEqual(cache.load().first?.title, "Shelf 0")
    }
}

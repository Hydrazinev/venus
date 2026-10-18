import XCTest
@testable import Venus

final class LabelTypographyTests: XCTestCase {
    func testShortTitlesAreBigAndLongTitlesSmaller() {
        XCTAssertGreaterThan(LabelTypography.titleScale(for: "STAY"), LabelTypography.titleScale(for: "Eastside Remix"))
        XCTAssertGreaterThan(LabelTypography.titleScale(for: "Eastside Remix"),
                             LabelTypography.titleScale(for: "Tera Mera Rishta - New Version (From \"Awarapan\")"))
    }

    func testScaleNeverGrowsAsTheTitleGetsLonger() {
        var previous = Double.infinity
        for length in 1...80 {
            let scale = LabelTypography.titleScale(for: String(repeating: "a", count: length))
            XCTAssertLessThanOrEqual(scale, previous)
            previous = scale
        }
    }

    func testScaleStaysInASaneRange() {
        for title in ["", "A", "STAY", String(repeating: "word ", count: 60)] {
            let scale = LabelTypography.titleScale(for: title)
            XCTAssertTrue((0.08...0.26).contains(scale), "\(title.prefix(10)) -> \(scale)")
        }
    }

    func testSurroundingWhitespaceDoesNotChangeTheSize() {
        XCTAssertEqual(LabelTypography.titleScale(for: "  STAY  "), LabelTypography.titleScale(for: "STAY"))
    }

    func testNonLatinTitlesCountByLetters() {
        XCTAssertEqual(LabelTypography.titleScale(for: "तेरे"), LabelTypography.titleScale(for: "abcd"))
    }
}

final class LibraryRefreshTests: XCTestCase {
    func testRefreshStartsWhenIdleLoadedOrFailed() {
        XCTAssertTrue(LibraryLoader.shouldStartRefresh(phase: .idle))
        XCTAssertTrue(LibraryLoader.shouldStartRefresh(phase: .loaded))
        XCTAssertTrue(LibraryLoader.shouldStartRefresh(phase: .failed))
    }

    func testRefreshDoesNotRestartAnUnfinishedLoad() {
        XCTAssertFalse(LibraryLoader.shouldStartRefresh(phase: .loading))
    }
}

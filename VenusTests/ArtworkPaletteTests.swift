import XCTest
import UIKit
@testable import Venus

final class ArtworkPaletteTests: XCTestCase {
    private func solid(_ color: UIColor, size: CGSize = CGSize(width: 40, height: 40)) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { ctx in
            color.setFill(); ctx.fill(CGRect(origin: .zero, size: size))
        }
    }

    private func split(top: UIColor, bottom: UIColor) -> UIImage {
        let size = CGSize(width: 40, height: 40)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            top.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 40, height: 20))
            bottom.setFill(); ctx.fill(CGRect(x: 0, y: 20, width: 40, height: 20))
        }
    }

    func testNilImageGivesFallback() {
        XCTAssertEqual(ArtworkPalette.from(nil), ArtworkPalette.fallback)
    }

    func testSolidRedStaysVividRed() {
        let p = ArtworkPalette.from(solid(.red))
        XCTAssertGreaterThan(p.top.r, 0.5)
        XCTAssertLessThan(p.top.g, 0.25)
        XCTAssertLessThanOrEqual(max(p.top.r, p.top.g, p.top.b), 0.85 + 0.001)
    }

    func testTwoDistinctHuesBothAppear() {
        let p = ArtworkPalette.from(split(top: .red, bottom: .blue))
        let reds = [p.top, p.bottom].filter { $0.r > $0.b }
        let blues = [p.top, p.bottom].filter { $0.b > $0.r }
        XCTAssertEqual(reds.count, 1)
        XCTAssertEqual(blues.count, 1)
    }

    func testSingleHueGivesDarkerSecondShade() {
        let p = ArtworkPalette.from(solid(.systemTeal))
        XCTAssertLessThan(max(p.bottom.r, p.bottom.g, p.bottom.b), max(p.top.r, p.top.g, p.top.b))
    }

    func testSmallVividAreaBeatsLargeGreyArea() {
        let size = CGSize(width: 40, height: 40)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor(white: 0.5, alpha: 1).setFill(); ctx.fill(CGRect(origin: .zero, size: size))
            UIColor.orange.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 12, height: 12))
        }
        let p = ArtworkPalette.from(img)
        XCTAssertGreaterThan(p.top.r, p.top.b + 0.2)   // orange, not grey
    }

    func testGreyscaleImageStillGivesUsableColors() {
        let p = ArtworkPalette.from(solid(UIColor(white: 0.5, alpha: 1)))
        XCTAssertGreaterThanOrEqual(max(p.top.r, p.top.g, p.top.b), 0.2 - 0.001)
    }

    func testPureBlackIsLiftedSoBackgroundIsNotFlat() {
        let p = ArtworkPalette.from(solid(.black))
        XCTAssertGreaterThanOrEqual(max(p.top.r, p.top.g, p.top.b), 0.2 - 0.001)
    }

    func testLabelTextIsDarkOnLightLabelAndLightOnDark() {
        XCTAssertTrue(ArtworkPalette.RGB(r: 0.9, g: 0.9, b: 0.9).prefersDarkText)
        XCTAssertFalse(ArtworkPalette.RGB(r: 0.1, g: 0.1, b: 0.2).prefersDarkText)
    }
}

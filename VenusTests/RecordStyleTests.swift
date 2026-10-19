import XCTest
@testable import Venus

final class RecordStyleTests: XCTestCase {
    private func palette(lum: Double, sat: Double, top: ArtworkPalette.RGB = .init(r: 0.3, g: 0.5, b: 0.6)) -> ArtworkPalette {
        ArtworkPalette(top: top, bottom: top.darkened(0.6), luminance: lum, saturation: sat)
    }

    func testDarkCoverGivesDarkMarbleWithLightLabelRing() {
        let s = RecordStyle.make(from: palette(lum: 0.2, sat: 0.2))
        XCTAssertEqual(s.texture, .marble)
        XCTAssertLessThan(s.body.r, 0.3)
        XCTAssertFalse(s.labelTextDark)
        XCTAssertGreaterThan(s.labelRing.r, 0.6)           // pale ring, like the STAY record
    }

    func testDarkBlackAndWhiteCoverGivesClassicGlossyBlackVinyl() {
        let s = RecordStyle.make(from: palette(lum: 0.25, sat: 0.02, top: .init(r: 0.35, g: 0.35, b: 0.35)))
        XCTAssertEqual(s.texture, .solid)
        XCTAssertLessThan(max(s.body.r, s.body.g, s.body.b), 0.1)
    }

    func testDarkBlackAndWhiteCoverGetsANeutralGreyLabelAndWhiteRing() {
        let s = RecordStyle.make(from: palette(lum: 0.25, sat: 0.02, top: .init(r: 0.35, g: 0.35, b: 0.35)))
        XCTAssertEqual(s.label.r, s.label.g, accuracy: 0.03)
        XCTAssertEqual(s.label.g, s.label.b, accuracy: 0.03)
        XCTAssertGreaterThan(s.labelRing.r, 0.85)
        XCTAssertFalse(s.labelTextDark)
    }

    func testDarkColoredCoverKeepsSmokyMarble() {
        XCTAssertEqual(RecordStyle.make(from: palette(lum: 0.22, sat: 0.2)).texture, .marble)
    }

    func testLightCoverGivesWhiteMarbleWithDarkText() {
        let s = RecordStyle.make(from: palette(lum: 0.85, sat: 0.05))
        XCTAssertEqual(s.texture, .marble)
        XCTAssertGreaterThan(s.body.r, 0.8)
        XCTAssertTrue(s.labelTextDark)
        XCTAssertLessThan(s.labelRing.r, 0.2)               // black ring, like the Ed Sheeran record
    }

    func testColorfulCoverGivesSplatterInTheCoversColor() {
        let pink = ArtworkPalette.RGB(r: 0.85, g: 0.3, b: 0.45)
        let s = RecordStyle.make(from: palette(lum: 0.5, sat: 0.6, top: pink))
        XCTAssertEqual(s.texture, .splatter)
        XCTAssertGreaterThan(s.body.r, s.body.b)            // still pink-ish, lightened
        XCTAssertGreaterThan(s.body.r, 0.8)
    }

    func testMidToneMutedCoverStillGetsReadableLabel() {
        let s = RecordStyle.make(from: palette(lum: 0.5, sat: 0.2))
        let labelLum = 0.299 * s.label.r + 0.587 * s.label.g + 0.114 * s.label.b
        XCTAssertEqual(s.labelTextDark, labelLum > 0.55)    // text contrasts with its label
    }

    func testDifferentCoversGiveDifferentRecords() {
        XCTAssertNotEqual(RecordStyle.make(from: palette(lum: 0.2, sat: 0.1)),
                          RecordStyle.make(from: palette(lum: 0.9, sat: 0.1)))
    }

    func testFallbackPaletteGivesAValidStyle() {
        let s = RecordStyle.make(from: .fallback)
        XCTAssertTrue((0...1).contains(s.body.r) && (0...1).contains(s.label.g))
    }
}

final class ArtworkMoodTests: XCTestCase {
    private func solid(_ color: UIColor) -> UIImage {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40), format: format).image { ctx in
            color.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 40, height: 40))
        }
    }

    func testBlackCoverIsDark() { XCTAssertLessThan(ArtworkPalette.from(solid(.black)).luminance, 0.1) }
    func testWhiteCoverIsLight() { XCTAssertGreaterThan(ArtworkPalette.from(solid(.white)).luminance, 0.9) }
    func testGreyCoverIsNotColorful() { XCTAssertLessThan(ArtworkPalette.from(solid(UIColor(white: 0.5, alpha: 1))).saturation, 0.1) }
    func testRedCoverIsColorful() { XCTAssertGreaterThan(ArtworkPalette.from(solid(.red)).saturation, 0.8) }
}

final class ClockTimeTests: XCTestCase {
    func testMinutesAndSeconds() {
        XCTAssertEqual(ClockTime.format(0), "0:00")
        XCTAssertEqual(ClockTime.format(65), "1:05")
        XCTAssertEqual(ClockTime.format(599.9), "9:59")
        XCTAssertEqual(ClockTime.format(3599), "59:59")
    }

    func testHoursAppearOnlyWhenNeeded() {
        XCTAssertEqual(ClockTime.format(3600), "1:00:00")
        XCTAssertEqual(ClockTime.format(3725), "1:02:05")
    }

    func testNegativeAndBrokenValuesShowZero() {
        XCTAssertEqual(ClockTime.format(-5), "0:00")
        XCTAssertEqual(ClockTime.format(.nan), "0:00")
        XCTAssertEqual(ClockTime.format(.infinity), "0:00")
    }
}

final class TonearmAngleTests: XCTestCase {
    func testParkedArmIsAtRest() {
        XCTAssertEqual(TonearmAngle.degrees(needleDown: false, progress: 0.5), 0)
    }

    func testPlayingArmSwingsOntoTheRecord() {
        XCTAssertGreaterThan(TonearmAngle.degrees(needleDown: true, progress: 0), 10)
    }

    func testArmMovesInwardAsTheSongProgresses() {
        let start = TonearmAngle.degrees(needleDown: true, progress: 0)
        let end = TonearmAngle.degrees(needleDown: true, progress: 1)
        XCTAssertGreaterThan(end, start)
        XCTAssertLessThan(end - start, 20)                  // a gentle drift, not a sweep
    }

    func testProgressIsClamped() {
        XCTAssertEqual(TonearmAngle.degrees(needleDown: true, progress: 5), TonearmAngle.degrees(needleDown: true, progress: 1))
        XCTAssertEqual(TonearmAngle.degrees(needleDown: true, progress: -2), TonearmAngle.degrees(needleDown: true, progress: 0))
        XCTAssertEqual(TonearmAngle.degrees(needleDown: true, progress: .nan), TonearmAngle.degrees(needleDown: true, progress: 0))
    }
}

final class TurntableBackdropTests: XCTestCase {
    private func p(lum: Double) -> ArtworkPalette {
        ArtworkPalette(top: .init(r: 0.4, g: 0.4, b: 0.4), bottom: .init(r: 0.3, g: 0.3, b: 0.3), luminance: lum, saturation: 0.02)
    }

    func testBackdropGoesFromAGlowAtTheTopToNearBlackAtTheBottom() {
        let b = TurntableBackdrop.make(from: p(lum: 0.3))
        XCTAssertGreaterThan(b.glow.r, b.bottom.r + 0.15)
        XCTAssertLessThan(max(b.bottom.r, b.bottom.g, b.bottom.b), 0.2)
    }

    func testBrighterCoversGetABrighterGlow() {
        XCTAssertGreaterThan(TurntableBackdrop.make(from: p(lum: 0.8)).glow.r, TurntableBackdrop.make(from: p(lum: 0.2)).glow.r)
    }

    func testAllColorsStayInRange() {
        for lum in [0.0, 0.5, 1.0] {
            let b = TurntableBackdrop.make(from: p(lum: lum))
            for c in [b.top, b.bottom, b.glow] { XCTAssertTrue((0...1).contains(c.r) && (0...1).contains(c.g) && (0...1).contains(c.b)) }
        }
    }
}

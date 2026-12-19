import XCTest
@testable import Venus

final class PosterTests: XCTestCase {
    private typealias RGB = ArtworkPalette.RGB

    func testTextReadsOnEveryCoverColor() {
        for r in stride(from: 0.0, through: 1, by: 0.2) { for g in stride(from: 0.0, through: 1, by: 0.2) { for b in stride(from: 0.0, through: 1, by: 0.2) {
            let top = RGB(r: r, g: g, b: b)
            for lum in [0.1, 0.8] {
                let c = PosterColors.make(from: ArtworkPalette(top: top, bottom: top.darkened(0.55), luminance: lum))
                XCTAssertGreaterThanOrEqual(PosterColors.contrast(c.title, c.record), 4.5, "\(top)")
                XCTAssertGreaterThanOrEqual(PosterColors.contrast(c.paperText, c.paper), 4.5, "\(top)")
            }
        } } }
    }

    func testColorsFollowTheCover() {
        let red = PosterColors.make(from: ArtworkPalette(top: RGB(r: 0.8, g: 0.1, b: 0.1), bottom: RGB(r: 0.4, g: 0.05, b: 0.05)))
        let blue = PosterColors.make(from: ArtworkPalette(top: RGB(r: 0.1, g: 0.2, b: 0.8), bottom: RGB(r: 0.8, g: 0.7, b: 0.1)))
        XCTAssertGreaterThan(red.record.r, red.record.b)
        XCTAssertGreaterThan(blue.record.b, blue.record.r)
        XCTAssertGreaterThan(blue.paper.r, blue.paper.b)                // the cover's second color: yellow paper
    }

    private func hsv(_ c: ArtworkPalette.RGB) -> (s: Double, v: Double) {
        let mx = max(c.r, c.g, c.b), mn = min(c.r, c.g, c.b); return (mx > 0 ? (mx - mn) / mx : 0, mx)
    }

    func testPaperIsBoldNotPale() {
        let c = PosterColors.make(from: ArtworkPalette(top: RGB(r: 0.8, g: 0.1, b: 0.1), bottom: RGB(r: 0.1, g: 0.5, b: 0.7), luminance: 0.45))
        XCTAssertFalse(c.isNight)
        XCTAssertGreaterThanOrEqual(hsv(c.paper).s, 0.5)
    }

    func testDarkCoversGetANightPosterAndBrightOnesALightOne() {
        let top = RGB(r: 0.2, g: 0.3, b: 0.9), bottom = RGB(r: 0.9, g: 0.6, b: 0.1)
        let night = PosterColors.make(from: ArtworkPalette(top: top, bottom: bottom, luminance: 0.12))
        let day = PosterColors.make(from: ArtworkPalette(top: top, bottom: bottom, luminance: 0.6))
        XCTAssertTrue(night.isNight); XCTAssertFalse(day.isNight)
        XCTAssertLessThan(hsv(night.paper).v, 0.3)                      // deep paper...
        XCTAssertGreaterThan(hsv(night.record).v, 0.8)                  // ...and a glowing record
        XCTAssertGreaterThan(hsv(day.paper).v, 0.8)
        XCTAssertGreaterThan(PosterColors.contrast(night.arm, night.paper), 4.5)      // the arm shows on either
        XCTAssertGreaterThan(PosterColors.contrast(day.arm, day.paper), 4.5)
    }

    func testRecordAlwaysStandsOutFromThePaper() {
        for hue in stride(from: 0.0, to: 1.0, by: 0.1) { for lum in [0.1, 0.6] {
            let top = RGB(r: 1 - hue, g: hue, b: 0.4)
            let c = PosterColors.make(from: ArtworkPalette(top: top, bottom: top.darkened(0.5), luminance: lum))
            XCTAssertGreaterThan(PosterColors.contrast(c.record, c.paper), 1.8, "\(top) \(lum)")
        } }
    }

    func testBlackAndWhiteCoversStillGetADifferentColorPerSong() {
        let grey = ArtworkPalette(top: RGB(r: 0.5, g: 0.5, b: 0.5), bottom: RGB(r: 0.3, g: 0.3, b: 0.3), luminance: 0.6, saturation: 0)
        let a = PosterColors.make(from: grey, seed: PosterPattern.seed(for: "Song A|Someone"))
        let b = PosterColors.make(from: grey, seed: PosterPattern.seed(for: "Another Song|Other"))
        XCTAssertNotEqual(a.paper, b.paper)
        XCTAssertGreaterThanOrEqual(hsv(a.paper).s, 0.5)
    }

    func testLibraryCanAlwaysAskForTheLightPoster() {
        let dark = ArtworkPalette(top: RGB(r: 0.2, g: 0.3, b: 0.9), bottom: RGB(r: 0.9, g: 0.6, b: 0.1), luminance: 0.1)
        XCTAssertFalse(PosterColors.make(from: dark, allowNight: false).isNight)
    }

    func testPatternsAreStablePerSongAndAllGetUsed() {
        XCTAssertEqual(PosterPattern.seed(for: "Midnight City|M83"), PosterPattern.seed(for: "Midnight City|M83"))
        XCTAssertNotEqual(PosterPattern.seed(for: "Midnight City|M83"), PosterPattern.seed(for: "Midnight City|M84"))
        var seen = Set<PosterPatternKind>()
        for i in 0..<60 { seen.insert(PosterPattern.kind(forSeed: PosterPattern.seed(for: "song \(i)"))) }
        XCTAssertEqual(seen.count, PosterPatternKind.allCases.count)
    }

    func testNeedleFollowsTheSongInward() {
        for p in [0.0, 0.5, 1.0] {
            let r = ArmGeometry.needleRadius(needleDown: true, progress: p), tip = ArmGeometry.needle(at: r)
            XCTAssertEqual(hypot(tip.x, tip.y), r, accuracy: 0.001)
            XCTAssertEqual(hypot(tip.x - ArmGeometry.pivot.x, tip.y - ArmGeometry.pivot.y), ArmGeometry.length, accuracy: 0.001)
        }
        XCTAssertLessThan(ArmGeometry.needleRadius(needleDown: true, progress: 1), ArmGeometry.needleRadius(needleDown: true, progress: 0))
        XCTAssertGreaterThan(ArmGeometry.needleRadius(needleDown: false, progress: 0.5), 1)     // off the record
        XCTAssertTrue(ArmGeometry.degrees(needleDown: true, progress: .nan).isFinite)
    }

    func testCoverIsWholeAndClearOfTheNeedle() {
        for size in [CGSize(width: 1133, height: 744), CGSize(width: 744, height: 1133), CGSize(width: 1376, height: 1032), CGSize(width: 1032, height: 1376)] {
            let l = PosterLayout(size: size), half = l.sleeveSide / 2 * 1.06
            let sleeve = CGRect(x: l.sleeveCenter.x - half, y: l.sleeveCenter.y - half, width: half * 2, height: half * 2)
            XCTAssertTrue(CGRect(origin: .zero, size: size).contains(sleeve), "\(size)")
            for (down, p) in [(false, 0.0), (true, 0.0), (true, 1.0)] {
                let n = ArmGeometry.needle(at: ArmGeometry.needleRadius(needleDown: down, progress: p))
                let point = CGPoint(x: l.center.x + n.x * l.radius, y: l.center.y + n.y * l.radius)
                XCTAssertTrue(CGRect(origin: .zero, size: size).contains(point), "\(size)")
                XCTAssertFalse(sleeve.contains(point), "\(size)")
            }
        }
    }

    func testTitlesFitTheArc() {
        let long = String(repeating: "A very long song title ", count: 8)
        for title in ["Hi", "Happier Than Ever", "तुम ही हो", "夜に駆ける", "حبيبي يا نور العين", long, ""] {
            let fitted = ArcTitle.fit(title, radius: 500, span: 96)
            let room = 500 * ArcTitle.band * 96.0 * .pi / 180
            XCTAssertLessThanOrEqual(ArcTitle.pieces(fitted.text, size: fitted.size).width, room, title)
        }
        XCTAssertTrue(ArcTitle.fit(long, radius: 500, span: 96).text.hasSuffix("…"))
        XCTAssertNotNil(UIFont(name: VenusType.posterName, size: 12))
    }
}

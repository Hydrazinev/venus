import SwiftUI

/// The shape printed faintly on the paper behind the record. Each song picks one and always gets the same one.
enum PosterPatternKind: CaseIterable, Equatable {
    case rays, dots, waves, bubbles
}

enum PosterPattern {
    /// Always the same number for the same text (unlike Swift's own hashing, which changes every launch).
    static func seed(for text: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325               // FNV-1a
        for byte in text.utf8 { hash = (hash ^ UInt64(byte)) &* 0x100000001b3 }
        return hash
    }

    static func kind(forSeed seed: UInt64) -> PosterPatternKind {
        let all = PosterPatternKind.allCases
        return all[Int((seed >> 8) % UInt64(all.count))]
    }
}

/// Draws one pattern, centered on the record, in a color only slightly different from the paper.
struct PosterPatternView: View {
    let kind: PosterPatternKind
    let seed: UInt64
    let ink: Color
    let center: CGPoint
    let radius: CGFloat

    var body: some View {
        Canvas { gc, size in
            let reach = hypot(size.width, size.height)
            switch kind {
            case .rays:
                let rays = 28
                for i in stride(from: 0, to: rays, by: 2) {
                    var p = Path()
                    let a0 = Double(i) / Double(rays) * 2 * .pi, a1 = Double(i + 1) / Double(rays) * 2 * .pi
                    p.move(to: center)
                    p.addLine(to: CGPoint(x: center.x + CGFloat(cos(a0)) * reach, y: center.y + CGFloat(sin(a0)) * reach))
                    p.addLine(to: CGPoint(x: center.x + CGFloat(cos(a1)) * reach, y: center.y + CGFloat(sin(a1)) * reach))
                    p.closeSubpath()
                    gc.fill(p, with: .color(ink))
                }
            case .dots:
                let step = radius * 0.17
                var y = -step
                while y < size.height + step {
                    var x = -step
                    while x < size.width + step {
                        let row = Int(((y + step) / step).rounded())
                        let px = x + (row % 2 == 0 ? 0 : step / 2)
                        let far = min(1, max(0, (hypot(px - center.x, y - center.y) / radius - 0.9) / 2.2))
                        let r = step * (0.12 + 0.30 * far)
                        gc.fill(Path(ellipseIn: CGRect(x: px - r, y: y - r, width: r * 2, height: r * 2)), with: .color(ink))
                        x += step
                    }
                    y += step * 0.86
                }
            case .waves:
                let band = radius * 0.16, amplitude = radius * 0.07, wave = radius * 1.2
                var y = -band * 2
                var row = 0
                while y < size.height + band * 2 {
                    if row % 2 == 0 {
                        var p = Path()
                        p.move(to: CGPoint(x: 0, y: y))
                        for x in stride(from: 0.0, through: Double(size.width) + 12, by: 12) {
                            p.addLine(to: CGPoint(x: x, y: y + CGFloat(sin(x / Double(wave) * 2 * .pi)) * amplitude))
                        }
                        for x in stride(from: Double(size.width) + 12, through: 0, by: -12) {
                            p.addLine(to: CGPoint(x: x, y: y + band + CGFloat(sin(x / Double(wave) * 2 * .pi)) * amplitude))
                        }
                        p.closeSubpath()
                        gc.fill(p, with: .color(ink))
                    }
                    y += band; row += 1
                }
            case .bubbles:
                var rng = SeededRandom(seed: seed)
                for _ in 0..<9 {
                    let r = radius * (0.25 + CGFloat(rng.next()) * 0.7)
                    let x = CGFloat(rng.next()) * size.width, y = CGFloat(rng.next()) * size.height
                    gc.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(ink))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Deterministic generator, so a song's shapes are the same every time.
struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 6364136223846793005 &+ 1442695040888963407 }
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(1 << 53)
    }
}

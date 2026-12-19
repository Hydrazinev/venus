import SwiftUI
import CoreText

/// The song title, set along the record's edge. It shrinks to fit, and only then is shortened with an ellipsis.
struct ArcTitle: View {
    let title: String
    let radius: CGFloat             // of the record
    let color: Color
    var span = 122.0                // degrees it may use

    /// Counter-clockwise from 3 o'clock. Titles sit at the top, and longer ones grow to the left, clear of the arm.
    static let endDegrees = 54.0
    static let tracking = 0.022             // of the type size: letters lean together on a curve
    static let band = 0.815                 // middle of the free band, in radii

    struct Piece { let text: String; let mid: CGFloat }

    /// Letters and where their middles fall on a straight line. Joined scripts (Arabic and relatives) are kept in
    /// whole words, because their letters change shape when taken apart.
    static func pieces(_ s: String, size: CGFloat) -> (pieces: [Piece], width: CGFloat) {
        let font = UIFont(name: VenusType.posterName, size: size) ?? .systemFont(ofSize: size, weight: .black)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: font]))
        let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        let gap = size * tracking
        let joined = s.unicodeScalars.contains { (0x0600...0x08FF).contains($0.value) || (0xFB50...0xFEFF).contains($0.value) }
        var ranges: [Range<String.Index>] = []
        if joined {
            s.enumerateSubstrings(in: s.startIndex..., options: .byWords) { _, r, _, _ in ranges.append(r) }
        } else {
            var i = s.startIndex
            while i < s.endIndex { let n = s.index(after: i); ranges.append(i..<n); i = n }
        }
        return (ranges.map { r in
            let n = NSRange(r, in: s)
            let a = CTLineGetOffsetForStringIndex(line, n.location, nil)
            let b = CTLineGetOffsetForStringIndex(line, n.location + n.length, nil)
            return Piece(text: String(s[r]), mid: (a + b) / 2 + gap * CGFloat(n.location))
        }, width + gap * CGFloat(max(0, s.utf16.count - 1)))
    }

    /// The size and wording that fit on the arc.
    static func fit(_ title: String, radius: CGFloat, span: Double) -> (text: String, size: CGFloat) {
        let room = radius * band * CGFloat(span * .pi / 180) * 0.97
        let trial = pieces(title, size: 100).width
        guard trial > 0 else { return (title, radius * 0.2) }
        let size = min(radius * 0.235, room / trial * 100), smallest = radius * 0.085
        if size >= smallest { return (title, size) }
        var short = title
        while short.count > 1, pieces(short + "…", size: smallest).width > room { short.removeLast() }
        return (short.trimmingCharacters(in: .whitespaces) + "…", smallest)
    }

    var body: some View {
        let fitted = Self.fit(title, radius: radius, span: span)
        let set = Self.pieces(fitted.text, size: fitted.size)
        let cap = UIFont(name: VenusType.posterName, size: fitted.size)?.capHeight ?? fitted.size * 0.7
        let baseline = radius * Self.band - cap / 2
        let half = Double(set.width / (radius * Self.band)) / 2
        let middle = max(Double.pi / 2, Self.endDegrees * .pi / 180 + half)
        Canvas { gc, size in
            for piece in set.pieces {
                // Spacing is measured through the middle of the letters, so they do not crowd at their feet.
                let turn = Double((piece.mid - set.width / 2) / (radius * Self.band)) + .pi / 2 - middle
                var g = gc
                g.translateBy(x: size.width / 2, y: size.height / 2)
                g.rotate(by: .radians(turn))
                let text = gc.resolve(Text(piece.text).font(VenusType.display(fitted.size)).foregroundStyle(color))
                let box = text.measure(in: CGSize(width: 4000, height: 4000))
                g.draw(text, at: CGPoint(x: -box.width / 2, y: -baseline - text.firstBaseline(in: box)), anchor: .topLeading)
            }
        }
        .frame(width: radius * 2, height: radius * 2)
        .allowsHitTesting(false)
        .accessibilityElement().accessibilityLabel(title)
    }
}

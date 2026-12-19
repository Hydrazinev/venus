import Foundation

/// The flat inks of the poster, mixed from the cover. A bright cover gives a light poster: a dark record on bold
/// colored paper. A dark, moody cover gives a night poster: a glowing record on deep paper. The paper takes the
/// cover's second color (or, for a one-color cover, a contrasting one; for a black-and-white cover, a color picked
/// from `seed` so every song still looks different).
struct PosterColors: Equatable {
    typealias RGB = ArtworkPalette.RGB
    var record: RGB
    var paper: RGB
    var title: RGB          // on the record
    var paperText: RGB      // on the paper
    var arm: RGB
    var pattern: RGB        // the shapes printed faintly on the paper
    var isNight: Bool

    /// `allowNight: false` always gives the light poster, for screens that put white text on the record's color.
    static func make(from p: ArtworkPalette, seed: UInt64 = 0, allowNight: Bool = true) -> PosterColors {
        let mono = chroma(p.top) < 0.12                                        // black-and-white cover
        let night = allowNight && p.luminance < (mono ? 0.4 : 0.30)

        var record: RGB
        if mono { record = night ? RGB(r: 0.94, g: 0.94, b: 0.93) : RGB(r: 0.10, g: 0.10, b: 0.10) }
        else if night { record = fromHSV(hue(p.top), min(1, max(0.55, chroma(p.top) * 1.2)), 0.90) }          // lit from within
        else if chroma(p.top) > 0.35 { record = fromHSV(hue(p.top), min(1, chroma(p.top) * 1.25), max(p.top.r, p.top.g, p.top.b)) }  // printing ink is purer
        else { record = p.top }

        if night { for _ in 0..<30 where luminance(record) < 0.24 { record = record.lightened(0.05) } }   // bright enough for dark lettering

        let mainHue = hue(p.top), secondHue = hue(p.bottom)
        let apart = min(abs(mainHue - secondHue), 360 - abs(mainHue - secondHue))
        let paperHue: Double
        if mono { paperHue = Double(seed % 360) }
        else { paperHue = chroma(p.bottom) >= 0.12 && apart > 35 ? secondHue : (mainHue + 220).truncatingRemainder(dividingBy: 360) }
        let boldness = mono ? 0.62 : min(0.80, 0.50 + 0.35 * chroma(p.top))
        var paper = night ? fromHSV(paperHue, min(0.75, boldness), 0.20) : fromHSV(paperHue, boldness, 0.90)
        if !night {                                                  // blues and purples are dark even when "bright": keep the paper light enough for dark ink
            for _ in 0..<30 where luminance(paper) < 0.32 { paper = paper.lightened(0.06) }
        }

        if night {
            let title = darken(record.darkened(0.15)) { contrast($0, record) >= 4.5 }          // dark lettering on the bright record
            var amount = 0.85, paperText = paper.lightened(amount)
            for _ in 0..<20 where contrast(paperText, paper) < 4.5 { amount = min(1, amount + 0.03); paperText = paper.lightened(amount) }
            return PosterColors(record: record, paper: paper, title: title, paperText: paperText,
                                arm: RGB(r: 0.96, g: 0.96, b: 0.95), pattern: mix(paper, record, 0.14), isNight: true)
        }
        let title = mono ? RGB(r: 0.96, g: 0.96, b: 0.95) : p.top.lightened(0.88)
        let darker = darken(record) { contrast(title, $0) >= 4.5 }                              // the title must always read
        let paperText = darken(darker) { contrast($0, paper) >= 4.5 }
        return PosterColors(record: darker, paper: paper, title: title, paperText: paperText,
                            arm: RGB(r: 0.05, g: 0.05, b: 0.05), pattern: mix(paper, darker, 0.15), isNight: false)
    }

    /// Darkens `color` step by step until `enough` is true; at worst it ends at black. Never loops forever.
    private static func darken(_ color: RGB, until enough: (RGB) -> Bool) -> RGB {
        var c = color
        for _ in 0..<120 {
            if enough(c) { return c }
            c = c.darkened(0.93)
        }
        return RGB(r: 0, g: 0, b: 0)
    }

    static func luminance(_ c: RGB) -> Double {
        func lin(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
    }

    /// `a` mixed toward `b` by `amount` (0...1).
    static func mix(_ a: RGB, _ b: RGB, _ amount: Double) -> RGB {
        RGB(r: a.r + (b.r - a.r) * amount, g: a.g + (b.g - a.g) * amount, b: a.b + (b.b - a.b) * amount)
    }

    /// WCAG contrast ratio (1 ... 21).
    static func contrast(_ a: RGB, _ b: RGB) -> Double {
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    private static func chroma(_ c: RGB) -> Double {
        let mx = max(c.r, c.g, c.b); return mx > 0 ? (mx - min(c.r, c.g, c.b)) / mx : 0
    }

    private static func hue(_ c: RGB) -> Double {
        let mx = max(c.r, c.g, c.b), d = mx - min(c.r, c.g, c.b)
        guard d > 0 else { return 0 }
        let h = mx == c.r ? (c.g - c.b) / d : mx == c.g ? 2 + (c.b - c.r) / d : 4 + (c.r - c.g) / d
        return h < 0 ? h * 60 + 360 : h * 60
    }

    private static func fromHSV(_ h: Double, _ s: Double, _ v: Double) -> RGB {
        func f(_ n: Double) -> Double {
            let k = (n + h / 60).truncatingRemainder(dividingBy: 6)
            return v - v * s * max(0, min(k, 4 - k, 1))
        }
        return RGB(r: f(5), g: f(3), b: f(1))
    }
}

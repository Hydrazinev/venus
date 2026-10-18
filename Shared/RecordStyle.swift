import Foundation

/// How the record looks for a given cover, the way MD Vinyl matches them: a dark cover gets smoky
/// black marble with a pale label ring, a white cover gets white marble with a black ring, and a
/// colorful cover gets splatter in the cover's color, and a dark black-and-white cover gets classic glossy black.
struct RecordStyle: Equatable {
    enum Texture { case marble, splatter, solid }

    var texture: Texture
    var body: ArtworkPalette.RGB
    var veins: ArtworkPalette.RGB          // marble swirls / splatter marks
    var label: ArtworkPalette.RGB
    var labelRing: ArtworkPalette.RGB
    var labelTextDark: Bool

    static func make(from p: ArtworkPalette) -> RecordStyle {
        typealias C = ArtworkPalette.RGB
        if p.saturation >= 0.45 {                                   // colorful: splatter in the cover's color
            return RecordStyle(texture: .splatter, body: p.top.lightened(0.55), veins: C(r: 0.05, g: 0.05, b: 0.06),
                               label: p.top, labelRing: C(r: 0.04, g: 0.04, b: 0.05), labelTextDark: p.top.prefersDarkText)
        }
        if p.luminance < 0.4 && p.saturation < 0.08 {               // dark black-and-white cover: classic glossy black
            return RecordStyle(texture: .solid, body: C(r: 0.035, g: 0.035, b: 0.04), veins: C(r: 0, g: 0, b: 0),
                               label: C(r: 0.13, g: 0.13, b: 0.14), labelRing: C(r: 0.96, g: 0.96, b: 0.96), labelTextDark: false)
        }
        if p.luminance < 0.4 {                                      // dark: smoky black marble, pale ring
            let label = C(r: 0.09, g: 0.10, b: 0.14)
            return RecordStyle(texture: .marble, body: mix(C(r: 0.12, g: 0.13, b: 0.16), p.top, 0.12),
                               veins: C(r: 0.0, g: 0.0, b: 0.0), label: label,
                               labelRing: p.top.lightened(0.75), labelTextDark: false)
        }
        if p.luminance > 0.62 {                                     // light: white marble, black ring
            let label = C(r: 0.90, g: 0.90, b: 0.90)
            return RecordStyle(texture: .marble, body: C(r: 0.91, g: 0.91, b: 0.92),
                               veins: C(r: 0.20, g: 0.20, b: 0.22), label: label,
                               labelRing: C(r: 0.03, g: 0.03, b: 0.03), labelTextDark: label.prefersDarkText)
        }
        let label = p.top.toned()                                   // in between: the cover's tone
        return RecordStyle(texture: .marble, body: mix(C(r: 0.30, g: 0.31, b: 0.34), p.top, 0.25),
                           veins: C(r: 0.02, g: 0.02, b: 0.03), label: label,
                           labelRing: C(r: 0.92, g: 0.92, b: 0.94), labelTextDark: label.prefersDarkText)
    }

    private static func mix(_ a: ArtworkPalette.RGB, _ b: ArtworkPalette.RGB, _ t: Double) -> ArtworkPalette.RGB {
        ArtworkPalette.RGB(r: a.r * (1 - t) + b.r * t, g: a.g * (1 - t) + b.g * t, b: a.b * (1 - t) + b.b * t)
    }
}

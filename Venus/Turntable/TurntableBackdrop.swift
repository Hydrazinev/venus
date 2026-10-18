import Foundation

/// The colors behind the turntable. A colorful cover gives a vivid gradient; a dark or black-and-white
/// cover fades to near black. Either way a soft spotlight glows behind the record.
struct TurntableBackdrop: Equatable {
    var top: ArtworkPalette.RGB
    var bottom: ArtworkPalette.RGB
    var glow: ArtworkPalette.RGB

    static func make(from p: ArtworkPalette) -> TurntableBackdrop {
        let mono = 1 - min(1, max(0, p.saturation) * 2.5)            // 0 = colorful ... 1 = black and white
        let base = p.top
        return TurntableBackdrop(
            top: base.darkened(1 - 0.45 * mono),
            bottom: (mono > 0.5 ? base : p.bottom).darkened(0.55 - 0.43 * mono),
            glow: base.lightened(0.15 + 0.35 * min(1, max(0, p.luminance))))
    }
}

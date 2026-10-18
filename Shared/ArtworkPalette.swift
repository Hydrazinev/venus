import SwiftUI
import UIKit

/// Two background colors taken from album art: the average of the top half and of the
/// bottom half, toned so white UI stays readable and the gradient is never flat black.
struct ArtworkPalette: Equatable, Codable {
    struct RGB: Equatable, Codable {
        var r: Double, g: Double, b: Double
        var color: Color { Color(red: r, green: g, blue: b) }
        var prefersDarkText: Bool { 0.299 * r + 0.587 * g + 0.114 * b > 0.55 }

        /// Mixes toward white by `amount` (0...1).
        func lightened(_ amount: Double) -> RGB {
            RGB(r: r + (1 - r) * amount, g: g + (1 - g) * amount, b: b + (1 - b) * amount)
        }

        func darkened(_ factor: Double) -> RGB { RGB(r: r * factor, g: g * factor, b: b * factor) }

        /// Pushes saturation up (at least 0.45) and keeps brightness within 0.45...0.85.
        func vivid() -> RGB {
            let mx = max(r, g, b), mn = min(r, g, b)
            let sat = mx > 0 ? (mx - mn) / mx : 0
            let newSat = min(max(sat * 1.15, 0.45), 1)
            let newVal = min(max(mx, 0.45), 0.85)
            // Rebuild from the original hue ordering: scale around the max channel.
            func channel(_ c: Double) -> Double {
                let t = mx > 0 ? c / mx : 1            // 1 for the max channel
                return newVal * (1 - newSat * (1 - t))
            }
            return RGB(r: channel(r), g: channel(g), b: channel(b))
        }

        /// Scales so the brightest channel lies within 0.2...0.75.
        func toned() -> RGB {
            let peak = max(r, g, b)
            let target = min(max(peak, 0.2), 0.75)
            if peak < 0.001 { return RGB(r: target, g: target, b: target) }
            let k = target / peak
            return RGB(r: r * k, g: g * k, b: b * k)
        }
    }

    var top: RGB
    var bottom: RGB
    /// Overall brightness (0 dark ... 1 white) and colorfulness (0 grey ... 1 vivid) of the whole cover.
    var luminance: Double = 0.4
    var saturation: Double = 0.3

    /// Changes whenever the colors change; used to crossfade between palettes.
    var key: String {
        String(format: "%.2f-%.2f-%.2f-%.2f-%.2f-%.2f", top.r, top.g, top.b, bottom.r, bottom.g, bottom.b)
    }

    static let fallback = ArtworkPalette(top: RGB(r: 0.30, g: 0.30, b: 0.38), bottom: RGB(r: 0.55, g: 0.45, b: 0.45))

    /// Picks the cover's dominant *vivid* colors (weighted by saturation x brightness, so a small
    /// colorful area beats a large grey one), boosts them, and falls back to a toned average for
    /// near-greyscale covers. `top` is the main color; `bottom` is a distinct second hue if the
    /// cover has one, otherwise a darker shade of the main color.
    static func from(_ image: UIImage?) -> ArtworkPalette {
        guard let cg = image?.cgImage else { return fallback }
        let n = 16
        var pixels = [UInt8](repeating: 0, count: n * n * 4)
        guard let ctx = CGContext(data: &pixels, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return fallback }
        ctx.interpolationQuality = .medium
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: n, height: n))

        let bins = 12
        var weight = [Double](repeating: 0, count: bins)
        var sum = [(r: Double, g: Double, b: Double)](repeating: (0, 0, 0), count: bins)
        var avg = (r: 0.0, g: 0.0, b: 0.0)
        var satSum = 0.0
        for i in 0..<(n * n) {
            let r = Double(pixels[i * 4]) / 255, g = Double(pixels[i * 4 + 1]) / 255, b = Double(pixels[i * 4 + 2]) / 255
            avg.r += r; avg.g += g; avg.b += b
            let mx = max(r, g, b), mn = min(r, g, b)
            let sat = mx > 0 ? (mx - mn) / mx : 0
            satSum += sat
            guard mx > 0.15, sat > 0.15 else { continue }
            let hue = hueDegrees(r, g, b, mx, mn)
            let bin = min(Int(hue / (360.0 / Double(bins))), bins - 1)
            let w = sat * mx
            weight[bin] += w
            sum[bin].r += r * w; sum[bin].g += g * w; sum[bin].b += b * w
        }
        let count = Double(n * n)
        let averageRaw = RGB(r: avg.r / count, g: avg.g / count, b: avg.b / count)
        let average = averageRaw.toned()
        let luminance = 0.299 * averageRaw.r + 0.587 * averageRaw.g + 0.114 * averageRaw.b
        let saturation = satSum / count

        guard let main = weight.indices.max(by: { weight[$0] < weight[$1] }), weight[main] > 1.0 else {
            return ArtworkPalette(top: average, bottom: average.darkened(0.6), luminance: luminance, saturation: saturation)
        }
        func color(_ bin: Int) -> RGB { RGB(r: sum[bin].r / weight[bin], g: sum[bin].g / weight[bin], b: sum[bin].b / weight[bin]).vivid() }

        let primary = color(main)
        let second = weight.indices
            .filter { b in
                let d = abs(b - main); return min(d, bins - d) >= 2 && weight[b] >= weight[main] * 0.25
            }
            .max(by: { weight[$0] < weight[$1] })
        let secondary = second.map(color) ?? primary.darkened(0.55)
        return ArtworkPalette(top: primary, bottom: secondary, luminance: luminance, saturation: saturation)
    }

    private static func hueDegrees(_ r: Double, _ g: Double, _ b: Double, _ mx: Double, _ mn: Double) -> Double {
        let d = mx - mn
        guard d > 0 else { return 0 }
        var h: Double
        if mx == r { h = (g - b) / d } else if mx == g { h = 2 + (b - r) / d } else { h = 4 + (r - g) / d }
        h *= 60
        return h < 0 ? h + 360 : h
    }
}

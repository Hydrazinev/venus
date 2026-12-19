import CoreGraphics
import Foundation

/// Where the record and the album cover sit. The cover is large and lies behind the record, which overlaps
/// only its edge; both stay clear of the title and the arm.
struct PosterLayout: Equatable {
    let radius: CGFloat
    let center: CGPoint
    let sleeveSide: CGFloat
    let sleeveCenter: CGPoint
    let titleSpan: Double           // degrees of the record's edge the title may use

    init(size: CGSize) {
        let w = max(size.width, 1), h = max(size.height, 1), margin: CGFloat = 30
        let side: CGFloat
        if w > h * 1.1 {
            // Landscape: a big cover on the left, the record on the right overlapping only the cover's edge.
            radius = min(w * 0.30, h * 0.46)
            center = CGPoint(x: w - radius - w * 0.03, y: h * 0.54)
            side = min(h * 0.74, w * 0.46)
            sleeveCenter = CGPoint(x: margin + side / 2, y: h * 0.56)
            titleSpan = 96
        } else {
            // Portrait: the record above, the cover below with the record lying over its top edge.
            radius = min(w * 0.40, h * 0.30)
            center = CGPoint(x: w / 2, y: h * 0.33)
            let lap: CGFloat = 0.18, roomBelow = h - margin - (center.y + radius)
            side = min(w * 0.62, roomBelow / (1 - lap))
            sleeveCenter = CGPoint(x: margin + side / 2, y: h - margin - side / 2)
            titleSpan = 122
        }
        sleeveSide = side
    }
}

/// The tonearm, measured in record radii. It turns about a fixed pivot, so its needle really follows the grooves.
enum ArmGeometry {
    static let pivot = CGPoint(x: 0.80, y: -1.03)      // from the record's centre
    static let length = 0.66
    static let outerGroove = 0.955, innerGroove = 0.665, parked = 1.045

    static func needleRadius(needleDown: Bool, progress: Double) -> Double {
        guard needleDown else { return parked }
        let p = progress.isFinite ? min(max(progress, 0), 1) : 0
        return outerGroove + (innerGroove - outerGroove) * p
    }

    /// Where the needle is when it is `r` radii from the centre (where the arm's reach crosses that groove).
    static func needle(at r: Double) -> CGPoint {
        let px = Double(pivot.x), py = Double(pivot.y), d = hypot(px, py)
        let along = (d * d + r * r - length * length) / (2 * d)
        let side = max(0, r * r - along * along).squareRoot()
        let (ux, uy) = (px / d, py / d)
        return CGPoint(x: along * ux - side * uy, y: along * uy + side * ux)
    }

    /// Clockwise turn from "hanging straight down".
    static func degrees(needleDown: Bool, progress: Double) -> Double {
        let tip = needle(at: needleRadius(needleDown: needleDown, progress: progress))
        return atan2(Double(pivot.x - tip.x), Double(tip.y - pivot.y)) * 180 / .pi
    }
}

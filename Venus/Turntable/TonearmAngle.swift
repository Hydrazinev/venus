import Foundation

/// Where the tonearm points: parked beside the record, or swung onto it and drifting slowly
/// inward as the song progresses, like a real stylus following the groove.
enum TonearmAngle {
    static let parked = 0.0
    static let outerGroove = 16.0
    static let drift = 8.0           // extra degrees from the start of the song to the end

    static func degrees(needleDown: Bool, progress: Double) -> Double {
        guard needleDown else { return parked }
        let p = progress.isFinite ? min(max(progress, 0), 1) : 0
        return outerGroove + drift * p
    }
}

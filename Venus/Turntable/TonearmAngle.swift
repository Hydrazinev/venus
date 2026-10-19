import Foundation

/// Where the tonearm points: parked beside the record, or swung onto it and drifting slowly
/// inward as the song progresses, like a real stylus following the groove.
enum TonearmAngle {
    static let parked = 0.0
    static let outerGroove = 14.0       // degrees at the start of the song
    static let drift = 12.0             // extra degrees by the end of the song

    static func degrees(needleDown: Bool, progress: Double) -> Double {
        guard needleDown else { return parked }
        let p = progress.isFinite ? min(max(progress, 0), 1) : 0
        return outerGroove + drift * p
    }
}

/// "1:05" or "1:02:05".
enum ClockTime {
    static func format(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let total = Int(seconds)
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}

import CoreGraphics
import Foundation

enum AngleDelta {
    /// How far a finger turned around `center` between two touches, in degrees: positive clockwise on
    /// screen, negative counter-clockwise. Taking the shortest way round means crossing the left side
    /// of the record never reads as a whole turn.
    static func between(previous: CGPoint, current: CGPoint, center: CGPoint) -> Double {
        let (px, py) = (Double(previous.x - center.x), Double(previous.y - center.y))
        let (cx, cy) = (Double(current.x - center.x), Double(current.y - center.y))
        guard (px != 0 || py != 0), (cx != 0 || cy != 0) else { return 0 }
        var d = (atan2(cy, cx) - atan2(py, px)) * 180 / .pi
        while d > 180 { d -= 360 }
        while d <= -180 { d += 360 }
        return d
    }
}

/// Turning the record by hand to move through the song: clockwise goes forward, the other way goes back.
struct RollScrub: Equatable {
    let duration: TimeInterval
    private(set) var seconds: TimeInterval

    init(startSeconds: TimeInterval, duration: TimeInterval) {
        self.duration = duration.isFinite && duration > 0 ? duration : 0
        seconds = 0
        seconds = clamped(startSeconds.isFinite ? startSeconds : 0)
    }

    /// One full turn of the record is a sixteenth of the song: easy to aim, yet the whole song is within reach.
    static func secondsPerTurn(duration: TimeInterval) -> TimeInterval {
        guard duration.isFinite, duration > 0 else { return 12 }
        return min(max(duration / 16, 8), 30)
    }

    mutating func rotate(byDegrees degrees: Double) {
        guard degrees.isFinite else { return }
        seconds = clamped(seconds + degrees / 360 * Self.secondsPerTurn(duration: duration))
    }

    /// How far through the song (0...1).
    var progress: Double { duration > 0 ? seconds / duration : 0 }

    /// Never the very last second, so rolling to the end does not skip to the next song.
    private func clamped(_ value: TimeInterval) -> TimeInterval { min(max(value, 0), max(duration - 1, 0)) }
}

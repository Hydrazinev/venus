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
    private(set) var startSeconds: TimeInterval
    private(set) var seconds: TimeInterval

    init(startSeconds: TimeInterval, duration: TimeInterval) {
        self.duration = duration.isFinite && duration > 0 ? duration : 0
        self.startSeconds = 0
        seconds = 0
        let start = clamped(startSeconds.isFinite ? startSeconds : 0)
        self.startSeconds = start
        seconds = start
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

    /// True once the record has really been turned (more than a second of song), not just touched or wiggled.
    var isMoving: Bool { abs(seconds - startSeconds) >= 1 }

    /// How far through the song (0...1).
    var progress: Double { duration > 0 ? seconds / duration : 0 }

    /// Never the very last second, so rolling to the end does not skip to the next song.
    private func clamped(_ value: TimeInterval) -> TimeInterval { min(max(value, 0), max(duration - 1, 0)) }
}

/// How a record rolls off to the side and the next one rolls in, like a wheel along the ground.
enum RollMotion {
    /// How far a record turns after rolling `travel` points sideways: its own circumference is one full turn.
    static func degrees(forTravel travel: Double, radius: Double) -> Double {
        guard travel.isFinite, radius.isFinite, radius > 0 else { return 0 }
        return travel / radius * 180 / .pi
    }

    /// How far to roll: most of the way across the screen, but never a tiny nudge or a huge swing.
    static func distance(forScreenWidth width: Double) -> Double {
        guard width.isFinite else { return 600 }
        return min(max(width * 0.6, 300), 900)
    }

    /// Where the new record starts and where the old one goes: opposite sides, so one rolls in as the other rolls out.
    static func travel(direction: Double, distance: Double) -> (entering: Double, leaving: Double) {
        (direction * distance, -direction * distance)
    }
}

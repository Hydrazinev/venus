import SwiftUI

/// Keeps the record's rotation. It eases up to speed and coasts to a stop (like a real platter),
/// and never moves backwards, so starting and pausing look smooth.
final class SpinClock {
    /// Slow, calm spin: one revolution every 5 seconds.
    static let fullSpeed = 360.0 / 5.0          // degrees per second
    private let easing = 2.2                    // higher = reaches speed / stops faster

    private(set) var total: Double = 0          // unwrapped degrees
    private var speed: Double = 0
    private var last: Date?

    /// True while a finger is on the record: it stops under the finger instead of carrying on spinning.
    var holding = false

    /// Turns the record by hand, by this many degrees.
    func nudge(_ degrees: Double) { if degrees.isFinite { total += degrees } }

    func angle(at date: Date, spinning: Bool) -> Double {
        defer { last = date }
        if let last {
            let dt = min(max(date.timeIntervalSince(last), 0), 0.1)   // ignore long gaps (app suspended)
            let target = (spinning && !holding) ? Self.fullSpeed : 0
            if holding { speed = 0 } else { speed += (target - speed) * min(1, dt * easing) }
            total += speed * dt
        }
        return total.truncatingRemainder(dividingBy: 360)
    }
}

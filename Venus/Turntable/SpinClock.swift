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

    func angle(at date: Date, spinning: Bool) -> Double {
        defer { last = date }
        if let last {
            let dt = min(max(date.timeIntervalSince(last), 0), 0.1)   // ignore long gaps (app suspended)
            let target = spinning ? Self.fullSpeed : 0
            speed += (target - speed) * min(1, dt * easing)
            total += speed * dt
        }
        return total.truncatingRemainder(dividingBy: 360)
    }
}

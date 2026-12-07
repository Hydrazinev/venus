import CoreGraphics
import Foundation

/// Turns a finished drag on the turntable into a track change.
enum SwipeNavigation {
    static let minimumDistance: CGFloat = 80

    static func command(for translation: CGSize) -> PlaybackCommand? {
        guard abs(translation.width) >= minimumDistance,
              abs(translation.width) > abs(translation.height) * 1.5 else { return nil }
        return translation.width < 0 ? .next : .previous
    }

    /// A swipe that starts on the record: a quick flick changes the song, a slow drag turns the record.
    /// The two look alike for the first moment, so the time the finger took tells them apart.
    static let flickTimeLimit: TimeInterval = 0.45

    static func flickCommand(translation: CGSize, duration: TimeInterval) -> PlaybackCommand? {
        guard duration.isFinite, duration >= 0, duration <= flickTimeLimit else { return nil }
        return command(for: translation)
    }
}

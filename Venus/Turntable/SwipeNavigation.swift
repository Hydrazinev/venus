import CoreGraphics

/// Turns a finished drag on the turntable into a track change.
enum SwipeNavigation {
    static let minimumDistance: CGFloat = 80

    static func command(for translation: CGSize) -> PlaybackCommand? {
        guard abs(translation.width) >= minimumDistance,
              abs(translation.width) > abs(translation.height) * 1.5 else { return nil }
        return translation.width < 0 ? .next : .previous
    }
}

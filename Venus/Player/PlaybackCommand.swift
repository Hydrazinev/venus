import Foundation

enum PlaybackCommand: Equatable {
    case play, pause, next, previous
    case seek(TimeInterval)
}

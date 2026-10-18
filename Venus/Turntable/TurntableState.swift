import Foundation

/// Needle/spin state of the turntable. The player is the source of truth:
/// `apply` mirrors what is really playing; `dropNeedle`/`liftNeedle` turn user
/// gestures into commands for the player.
struct TurntableState: Equatable {
    var needleDown = false
    var isSpinning = false

    mutating func dropNeedle() -> PlaybackCommand? {
        guard !needleDown else { return nil }
        needleDown = true
        return .play
    }

    mutating func liftNeedle() -> PlaybackCommand? {
        guard needleDown else { return nil }
        needleDown = false
        return .pause
    }

    mutating func apply(_ nowPlaying: NowPlaying?) {
        let playing = nowPlaying?.isPlaying ?? false
        needleDown = playing
        isSpinning = playing
    }
}

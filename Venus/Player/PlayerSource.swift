import SwiftUI
import UIKit

/// The song as shown on the turntable. It changes only when its cover and colors are ready,
/// so title, cover and background switch together.
struct TrackDisplay: Equatable {
    var title: String
    var artist: String
}

/// What the turntable needs from whatever is playing music.
@MainActor
protocol PlayerSource: ObservableObject {
    var nowPlaying: NowPlaying? { get }
    var track: TrackDisplay? { get }
    var palette: ArtworkPalette { get }
    var artwork: UIImage? { get }
    func send(_ command: PlaybackCommand)
}

import SwiftUI

/// Stand-in for the YouTube Music bridge so the turntable can be seen and judged
/// before real playback is wired up. Replace with `MusicBridge` later.
@MainActor
final class DemoPlayer: PlayerSource {
    @Published private(set) var nowPlaying: NowPlaying?
    /// `-demoCover dark|light|vivid` picks the cover mood, to preview how the record follows it.
    let palette: ArtworkPalette = {
        switch UserDefaults.standard.string(forKey: "demoCover") {
        case "dark": return ArtworkPalette(top: .init(r: 0.25, g: 0.50, b: 0.60), bottom: .init(r: 0.10, g: 0.25, b: 0.35), luminance: 0.22, saturation: 0.25)
        case "mono": return ArtworkPalette(top: .init(r: 0.40, g: 0.40, b: 0.40), bottom: .init(r: 0.22, g: 0.22, b: 0.22), luminance: 0.30, saturation: 0.02)
        case "light": return ArtworkPalette(top: .init(r: 0.70, g: 0.70, b: 0.70), bottom: .init(r: 0.35, g: 0.35, b: 0.37), luminance: 0.85, saturation: 0.03)
        default: return ArtworkPalette(top: .init(r: 0.85, g: 0.30, b: 0.45), bottom: .init(r: 0.80, g: 0.50, b: 0.30), luminance: 0.5, saturation: 0.6)
        }
    }()
    let artwork: UIImage? = nil
    var track: TrackDisplay? { nowPlaying.map { TrackDisplay(title: $0.title, artist: $0.artist) } }
    private var timer: Timer?

    init() {
        nowPlaying = NowPlaying(title: UserDefaults.standard.string(forKey: "demoTitle") ?? "Midnight Drive",
                                artist: UserDefaults.standard.string(forKey: "demoArtist") ?? "Demo Artist & Friends",
                                artworkURL: nil, position: UserDefaults.standard.object(forKey: "demoPosition") as? Double ?? 60, duration: 200, isPlaying: UserDefaults.standard.bool(forKey: "demoPlaying"))
    }

    func send(_ command: PlaybackCommand) {
        guard var np = nowPlaying else { return }
        switch command {
        case .play: np.isPlaying = true
        case .pause: np.isPlaying = false
        case .next, .previous: np.position = 0
        case .seek(let t): np.position = t
        }
        nowPlaying = np
        timer?.invalidate()
        if np.isPlaying {
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self, var n = self.nowPlaying else { return }
                    n.position = min(n.position + 1, n.duration)
                    self.nowPlaying = n
                }
            }
        }
    }
}

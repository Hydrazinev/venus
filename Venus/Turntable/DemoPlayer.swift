import SwiftUI

/// Stand-in for the YouTube Music bridge so the turntable can be seen and judged
/// before real playback is wired up. Replace with `MusicBridge` later.
@MainActor
final class DemoPlayer: PlayerSource {
    @Published private(set) var nowPlaying: NowPlaying?
    /// `-demoCover dark|light|vivid|mono` picks the first cover mood, to preview how the record follows it.
    @Published private(set) var palette: ArtworkPalette

    /// Made-up songs, one per cover mood, so next / previous show the record changing with the cover.
    private static let songs: [(title: String, artist: String, mood: String)] = [
        ("Midnight Drive", "Demo Artist", "vivid"),
        ("Blue Hour", "The Placeholders", "dark"),
        ("Paper Moon", "Sample Band", "light"),
    ]
    private var index = 0

    static func palette(for mood: String?) -> ArtworkPalette {
        switch mood {
        case "dark": return ArtworkPalette(top: .init(r: 0.25, g: 0.50, b: 0.60), bottom: .init(r: 0.10, g: 0.25, b: 0.35), luminance: 0.22, saturation: 0.25)
        case "mono": return ArtworkPalette(top: .init(r: 0.40, g: 0.40, b: 0.40), bottom: .init(r: 0.22, g: 0.22, b: 0.22), luminance: 0.30, saturation: 0.02)
        case "light": return ArtworkPalette(top: .init(r: 0.70, g: 0.70, b: 0.70), bottom: .init(r: 0.35, g: 0.35, b: 0.37), luminance: 0.85, saturation: 0.03)
        default: return ArtworkPalette(top: .init(r: 0.85, g: 0.30, b: 0.45), bottom: .init(r: 0.80, g: 0.50, b: 0.30), luminance: 0.5, saturation: 0.6)
        }
    }
    let artwork: UIImage? = nil
    var track: TrackDisplay? { nowPlaying.map { TrackDisplay(title: $0.title, artist: $0.artist) } }
    private var timer: Timer?
    private var tour: Timer?

    init() {
        let defaults = UserDefaults.standard
        let mood = defaults.string(forKey: "demoCover")
        index = Self.songs.firstIndex { $0.mood == mood } ?? 0
        palette = Self.palette(for: mood)
        nowPlaying = NowPlaying(title: defaults.string(forKey: "demoTitle") ?? Self.songs[index].title,
                                artist: defaults.string(forKey: "demoArtist") ?? Self.songs[index].artist,
                                artworkURL: nil, position: defaults.object(forKey: "demoPosition") as? Double ?? 60, duration: 200, isPlaying: defaults.bool(forKey: "demoPlaying"))
        // `-demoTour YES`: plays, then moves to the next song every few seconds (for recording a preview).
        if defaults.bool(forKey: "demoTour") {
            tour = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: false) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    self.send(.play)
                    self.tour = Timer.scheduledTimer(withTimeInterval: 3.5, repeats: true) { [weak self] _ in
                        Task { @MainActor in self?.send(.next) }
                    }
                }
            }
        }
    }

    private func move(by step: Int) {
        index = (index + step + Self.songs.count) % Self.songs.count
        let song = Self.songs[index]
        palette = Self.palette(for: song.mood)
        guard var np = nowPlaying else { return }
        np.title = song.title
        np.artist = song.artist
        nowPlaying = np
    }

    func send(_ command: PlaybackCommand) {
        guard var np = nowPlaying else { return }
        switch command {
        case .play: np.isPlaying = true
        case .pause: np.isPlaying = false
        case .next: move(by: 1); np = nowPlaying ?? np; np.position = 0
        case .previous: move(by: -1); np = nowPlaying ?? np; np.position = 0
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

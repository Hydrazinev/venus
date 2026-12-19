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

    /// Made-up covers; the colors are then read from them just as they are from a real one.
    static func cover(for mood: String?) -> UIImage? {
        let ground: UIColor, shape: UIColor, small: UIColor
        switch mood {
        case "dark": (ground, shape, small) = (.init(red: 0.06, green: 0.20, blue: 0.42, alpha: 1), .init(red: 0.95, green: 0.78, blue: 0.35, alpha: 1), .black)
        case "light": (ground, shape, small) = (.init(white: 0.92, alpha: 1), .init(white: 0.08, alpha: 1), .init(white: 0.6, alpha: 1))
        case "mono": (ground, shape, small) = (.init(white: 0.12, alpha: 1), .init(white: 0.55, alpha: 1), .black)
        default: return UIImage(named: "DefaultCover")
        }
        return UIGraphicsImageRenderer(size: CGSize(width: 600, height: 600)).image { ctx in
            ground.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 600, height: 600))
            shape.setFill(); ctx.cgContext.fillEllipse(in: CGRect(x: 180, y: 110, width: 300, height: 300))
            small.setFill(); ctx.cgContext.fillEllipse(in: CGRect(x: 110, y: 280, width: 170, height: 170))
        }
    }
    @Published private(set) var artwork: UIImage?
    var track: TrackDisplay? { nowPlaying.map { TrackDisplay(title: $0.title, artist: $0.artist) } }
    private var timer: Timer?
    private var tour: Timer?

    init() {
        let defaults = UserDefaults.standard
        let mood = defaults.string(forKey: "demoCover")
        index = Self.songs.firstIndex { $0.mood == mood } ?? 0
        let cover = Self.cover(for: mood)
        artwork = cover
        palette = ArtworkPalette.from(cover)
        nowPlaying = NowPlaying(title: defaults.string(forKey: "demoTitle") ?? Self.songs[index].title,
                                artist: defaults.string(forKey: "demoArtist") ?? Self.songs[index].artist,
                                artworkURL: nil, position: defaults.object(forKey: "demoPosition") == nil ? 60 : defaults.double(forKey: "demoPosition"), duration: 200, isPlaying: defaults.bool(forKey: "demoPlaying"))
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
        artwork = Self.cover(for: song.mood)
        palette = ArtworkPalette.from(artwork)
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

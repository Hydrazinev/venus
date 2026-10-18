import Foundation

/// Decides when a new song may be shown. The page reports the new title before its cover (and
/// sometimes still reports the old cover URL), so the turntable waits until the title, cover and
/// colors can change together instead of showing a new title on the old cover.
struct TrackDisplayGate {
    static let sameCoverWait: TimeInterval = 0.5     // cover URL unchanged: assume same album art
    static let giveUpAfter: TimeInterval = 1.5       // cover never arrived: show the track anyway

    private(set) var committedKey: String?
    private(set) var committedArtworkURL: URL?
    private var pendingKey: String?
    private var pendingSince: Date?

    private static func key(_ np: NowPlaying) -> String { np.title + "|" + np.artist }

    mutating func shouldCommit(_ np: NowPlaying, artworkReady: Bool, now: Date) -> Bool {
        let key = Self.key(np)
        if key == committedKey {
            // Same song, but its real cover arrived after we gave up waiting: refresh it.
            pendingKey = nil
            return np.artworkURL != nil && np.artworkURL != committedArtworkURL && artworkReady
        }
        if key != pendingKey { pendingKey = key; pendingSince = now }
        let waited = now.timeIntervalSince(pendingSince ?? now)

        if committedKey == nil { return artworkReady || waited >= Self.giveUpAfter }          // first track
        if np.artworkURL != nil, np.artworkURL != committedArtworkURL, artworkReady { return true }
        if np.artworkURL == committedArtworkURL || np.artworkURL == nil, waited >= Self.sameCoverWait { return true }
        return waited >= Self.giveUpAfter
    }

    mutating func didCommit(_ np: NowPlaying) {
        committedKey = Self.key(np)
        committedArtworkURL = np.artworkURL
        pendingKey = nil
        pendingSince = nil
    }
}

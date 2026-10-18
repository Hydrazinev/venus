import Foundation

/// Turns the dictionary posted by the page observer into a `NowPlaying`.
/// Returns nil whenever the page does not look like a playing/loaded track,
/// so a page change shows an error state instead of crashing.
enum NowPlayingParser {
    static func parse(_ json: [String: Any]) -> NowPlaying? {
        if json["isAd"] as? Bool == true { return nil }
        guard let title = (json["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !title.isEmpty,
              let video = json["video"] as? [String: Any],
              let duration = video["duration"] as? Double, duration.isFinite, duration > 0
        else { return nil }

        let rawPosition = (video["currentTime"] as? Double) ?? 0
        let position = rawPosition.isFinite ? min(max(rawPosition, 0), duration) : 0
        let paused = (video["paused"] as? Bool) ?? true

        return NowPlaying(
            title: title,
            artist: artist(fromByline: json["byline"] as? String),
            artworkURL: upscaledArtwork(json["artworkSrc"] as? String),
            position: position,
            duration: duration,
            isPlaying: !paused
        )
    }

    /// Byline looks like "Artist A & Artist B • Album • Year"; the artist is the first segment.
    private static func artist(fromByline byline: String?) -> String {
        guard let byline else { return "" }
        let first = byline.components(separatedBy: "•").first ?? byline
        return first.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The page serves a 60px thumbnail; the size is encoded as `=w60-h60` in the URL.
    private static func upscaledArtwork(_ src: String?) -> URL? {
        guard let src, !src.isEmpty else { return nil }
        let bigger = src.replacingOccurrences(
            of: "=w\\d+-h\\d+", with: "=w600-h600", options: .regularExpression)
        return URL(string: bigger)
    }
}

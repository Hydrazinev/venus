import Foundation

/// The song to pick up again when Venus reopens: what it was, how far in, and enough to show it at once.
struct ResumePoint: Codable, Equatable {
    var videoId: String
    var listId: String?
    var title: String
    var artist: String
    var artworkURL: URL?
    var position: TimeInterval
    var duration: TimeInterval

    /// Letters, digits, dash and underscore only, so a saved value can never smuggle anything into an address.
    static func isValidID(_ s: String) -> Bool {
        s.range(of: "^[A-Za-z0-9_-]{5,64}$", options: .regularExpression) != nil
    }

    /// What to remember about the song that is playing. Nil when there is nothing sensible to resume.
    static func make(from np: NowPlaying, videoId: String?, listId: String?) -> ResumePoint? {
        guard let videoId, isValidID(videoId), np.duration.isFinite, np.duration > 0 else { return nil }
        var list: String?
        if let listId, !listId.isEmpty {
            guard isValidID(listId) else { return nil }
            list = listId
        }
        // In the last few seconds, resume at the start of the song instead of its tail end.
        let position = np.position > np.duration - 8 ? 0 : max(0, np.position.rounded(.down))
        return ResumePoint(videoId: videoId, listId: list, title: np.title, artist: np.artist,
                           artworkURL: np.artworkURL, position: position, duration: np.duration)
    }

    /// How the record looks while it waits: the same song, paused at the saved spot.
    var asNowPlaying: NowPlaying {
        NowPlaying(title: title, artist: artist, artworkURL: artworkURL, position: position, duration: duration, isPlaying: false)
    }

    /// The YouTube Music address that reopens this song (with its queue) at the saved second.
    var url: URL? {
        guard Self.isValidID(videoId) else { return nil }
        var address = "https://music.youtube.com/watch?v=\(videoId)"
        if let listId {
            guard Self.isValidID(listId) else { return nil }
            address += "&list=\(listId)"
        }
        if position >= 3 { address += "&t=\(Int(position))" }
        return URL(string: address)
    }
}

/// Keeps the resume point on the device between launches.
struct ResumeStore {
    static let key = "venus.resume.v1"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    func load() -> ResumePoint? {
        guard let data = defaults.data(forKey: Self.key),
              let point = try? JSONDecoder().decode(ResumePoint.self, from: data),
              ResumePoint.isValidID(point.videoId), point.listId.map(ResumePoint.isValidID) ?? true else { return nil }
        return point
    }

    func save(_ point: ResumePoint) {
        guard ResumePoint.isValidID(point.videoId), point.listId.map(ResumePoint.isValidID) ?? true,
              let data = try? JSONEncoder().encode(point) else { return }
        defaults.set(data, forKey: Self.key)
    }

    func clear() { defaults.removeObject(forKey: Self.key) }
}

/// What to do while a song is being reopened: wait for the page to load it, jump to the saved spot once,
/// then finish.
enum ResumeStep: Equatable {
    case wait, seek(TimeInterval), done

    static func decide(target: ResumePoint, observedVideoId: String?, position: TimeInterval,
                       duration: TimeInterval, alreadySeeked: Bool) -> ResumeStep {
        guard observedVideoId == target.videoId, duration > 0 else { return .wait }
        if target.position < 3 { return .done }                          // it is meant to start at the beginning
        if abs(position - target.position) <= 3 { return .done }         // already there
        return alreadySeeked ? .wait : .seek(target.position)
    }
}

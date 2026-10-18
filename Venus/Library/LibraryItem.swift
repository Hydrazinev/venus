import Foundation

struct LibraryItem: Identifiable, Equatable, Codable {
    enum Kind: String, Codable { case song, album, playlist }
    let id: String
    let title: String
    let subtitle: String
    let artworkURL: URL?
    let kind: Kind

    /// Covers to try in order. Cards that are not yet on screen carry only a 1-pixel placeholder
    /// instead of a cover, so songs fall back to the video thumbnail: the album art centered in a
    /// wide frame, which the UI crops to a square.
    var coverURLs: [URL] {
        var urls: [URL] = []
        if let artworkURL { urls.append(artworkURL) }
        if kind == .song {
            urls.append(URL(string: "https://i.ytimg.com/vi/\(id)/maxresdefault.jpg")!)
            urls.append(URL(string: "https://i.ytimg.com/vi/\(id)/hqdefault.jpg")!)
        }
        return urls
    }

    /// Playlists start from `watch?list=` (plays the first track). Albums open their page; the
    /// bridge then presses the page's play button (unverified - no album was available to observe).
    var playURL: URL {
        switch kind {
        case .song: URL(string: "https://music.youtube.com/watch?v=\(id)&list=RDAMVM\(id)")!
        case .playlist: URL(string: "https://music.youtube.com/watch?list=\(id)")!
        case .album: URL(string: "https://music.youtube.com/browse/\(id)")!
        }
    }
}

/// A row of recommendations on the YouTube Music home page ("Your daily discover", ...).
struct HomeShelf: Identifiable, Equatable, Codable {
    let title: String
    let items: [LibraryItem]
    var id: String { title + (items.first?.id ?? "") }
}

/// An album or playlist page: its cover and the songs on it.
struct AlbumDetail: Equatable {
    let title: String
    let coverURL: URL?
    let tracks: [AlbumTrack]
}

struct AlbumTrack: Identifiable, Equatable {
    let id: String                 // video id
    let number: String?
    let title: String
    let subtitle: String
    let duration: String
    /// Keeps the album/playlist as the queue, so the music carries on in order after this song.
    let playURL: URL
}

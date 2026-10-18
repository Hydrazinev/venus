import Foundation

struct NowPlaying: Equatable, Codable {
    var title: String
    var artist: String
    var artworkURL: URL?
    var position: TimeInterval
    var duration: TimeInterval
    var isPlaying: Bool
}

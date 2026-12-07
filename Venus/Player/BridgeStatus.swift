import Foundation

enum BridgeStatus: Equatable {
    case signedOut, ready, unreadable

    /// `signInVisible` is an unverified heuristic (see notes file); `hasBar` is observed.
    static func evaluate(_ payload: [String: Any]) -> BridgeStatus {
        if payload["signInVisible"] as? Bool == true { return .signedOut }
        // The player bar, or the media session standing in for it when the page has no bar.
        if payload["hasBar"] as? Bool != true && payload["source"] as? String != "media" { return .unreadable }
        return .ready
    }
}

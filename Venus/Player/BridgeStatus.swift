import Foundation

enum BridgeStatus: Equatable {
    case signedOut, ready, unreadable

    /// `signInVisible` is an unverified heuristic (see notes file); `hasBar` is observed.
    static func evaluate(_ payload: [String: Any]) -> BridgeStatus {
        if payload["signInVisible"] as? Bool == true { return .signedOut }
        if payload["hasBar"] as? Bool != true { return .unreadable }
        return .ready
    }
}

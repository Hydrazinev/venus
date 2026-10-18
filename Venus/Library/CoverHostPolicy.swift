import Foundation

/// Cover pictures come from addresses found on YouTube Music's pages. Only fetch them from
/// Google/YouTube's own picture servers, over HTTPS, so a changed or tampered page can never make
/// the app contact some other server (which would reveal your IP address).
enum CoverHostPolicy {
    private static let allowedDomains = ["ytimg.com", "googleusercontent.com", "ggpht.com", "youtube.com", "gstatic.com"]

    static func isAllowed(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased() else { return false }
        return allowedDomains.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    static func filter(_ urls: [URL]) -> [URL] { urls.filter(isAllowed) }
}

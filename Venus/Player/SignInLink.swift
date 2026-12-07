import Foundation

/// Where "Sign in with Google" goes: Google's own sign-in for YouTube, which comes back to YouTube Music.
/// It opens in the same web view that plays the music, because that page's cookies are the sign-in;
/// a separate Google sign-in (a system sheet or OAuth) would not sign that page in.
enum SignInLink {
    /// The link YouTube Music's own "Sign in" button used (observed 2026-12-07, see the notes file).
    static let fallback = URL(string: "https://accounts.google.com/ServiceLogin?ltmpl=music&service=youtube&uilel=3&passive=true&continue=https%3A%2F%2Fwww.youtube.com%2Fsignin%3Faction_handle_signin%3Dtrue%26app%3Ddesktop%26next%3Dhttps%253A%252F%252Fmusic.youtube.com%252F")!

    /// Prefers the link read from the page (it follows Google's changes), but only if it really is Google's sign-in.
    static func resolve(found: String?) -> URL {
        guard let found, let url = URL(string: found),
              url.scheme == "https", url.host == "accounts.google.com" else { return fallback }
        return url
    }

    /// Reads the "Sign in" link on the YouTube Music page.
    static let readScript = "(() => { const a = document.querySelector('a[href*=\"accounts.google.com/ServiceLogin\"]'); return a ? a.href : null; })()"
}

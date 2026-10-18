import SwiftUI
import WebKit
import AVFoundation

/// Hosts music.youtube.com in a signed-in WKWebView, reads the player state from the
/// page and sends commands to it. Unofficial: when the page changes, parsing fails
/// and `status` becomes `.unreadable` instead of anything crashing.
@MainActor
final class MusicBridge: NSObject, ObservableObject, PlayerSource, WKScriptMessageHandler, WKNavigationDelegate {
    @Published private(set) var nowPlaying: NowPlaying?
    @Published private(set) var status: BridgeStatus = .unreadable
    /// Temporary diagnostics shown on screen while the page integration is being verified.
    @Published private(set) var debugLine = "no message from page yet"
    /// Until a song is shown, the background follows the app's own cover.
    @Published private(set) var palette = ArtworkPalette.from(UIImage(named: "DefaultCover"))
    @Published private(set) var artwork: UIImage?
    @Published private(set) var track: TrackDisplay?
    private var gate = TrackDisplayGate()
    /// Last cover fetched; `image == nil` means the fetch failed (treated as ready so we never wait forever).
    private var artworkCache: (url: URL, image: UIImage?)?
    private var loadingURL: URL?

    let webView: WKWebView
    private static let home = URL(string: "https://music.youtube.com/")!

    override init() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.websiteDataStore = .default()          // keeps the sign-in between launches
        let userContent = WKUserContentController()
        userContent.addUserScript(WKUserScript(source: PlayerScript.keepVisible,
                                               injectionTime: .atDocumentStart, forMainFrameOnly: true))
        userContent.addUserScript(WKUserScript(source: PlayerScript.stateObserver,
                                               injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        config.userContentController = userContent
        webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
        super.init()
        userContent.add(WeakHandler(self), name: "venus")
        webView.navigationDelegate = self
        #if DEBUG
        webView.isInspectable = true      // Safari Web Inspector, development builds only
        #endif
        // Activating the audio session can block, so keep it off the main thread.
        DispatchQueue.global(qos: .userInitiated).async {
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playback, mode: .default)
            try? session.setActive(true)
        }
        webView.load(URLRequest(url: Self.home))
    }

    func send(_ command: PlaybackCommand) {
        webView.evaluateJavaScript(PlayerScript.javaScript(for: command), completionHandler: nil)
    }

    /// Shows a new song only once its cover has loaded (see `TrackDisplayGate`), so the title,
    /// cover and colors change together.
    private func advanceDisplay(_ np: NowPlaying) {
        fetchArtworkIfNeeded(np.artworkURL)
        let ready = np.artworkURL == nil || artworkCache?.url == np.artworkURL
        guard gate.shouldCommit(np, artworkReady: ready, now: Date()) else { return }
        let image = (np.artworkURL != nil && artworkCache?.url == np.artworkURL) ? artworkCache?.image : nil
        track = TrackDisplay(title: np.title, artist: np.artist)
        artwork = image
        palette = ArtworkPalette.from(image)
        gate.didCommit(np)
    }

    private func fetchArtworkIfNeeded(_ url: URL?) {
        guard let url, CoverHostPolicy.isAllowed(url), url != artworkCache?.url, url != loadingURL else { return }
        loadingURL = url
        Task { [weak self] in
            let data = try? await URLSession.shared.data(from: url).0
            guard let self else { return }
            self.artworkCache = (url, data.flatMap(UIImage.init(data:)))
            if self.loadingURL == url { self.loadingURL = nil }
        }
    }

    /// Starts a library item in the main web view. Playlists autoplay from `watch?list=`;
    /// for albums the page's play button is pressed once the album page has loaded.
    func play(_ item: LibraryItem) {
        webView.load(URLRequest(url: item.playURL))
        guard item.kind == .album else { return }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            _ = try? await self?.webView.evaluateJavaScript("document.querySelector('ytmusic-play-button-renderer')?.click()")
        }
    }

    /// Plays one song from an album/playlist; its link keeps the album as the queue.
    func play(_ track: AlbumTrack) {
        webView.load(URLRequest(url: track.playURL))
    }

    /// Asks the cookie store for its cookies, which makes WebKit flush the sign-in to disk.
    func persistSession() {
        webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { _ in }
    }

    func reload() { webView.load(URLRequest(url: Self.home)) }

    nonisolated func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let payload = message.body as? [String: Any] else { return }
        Task { @MainActor in
            status = BridgeStatus.evaluate(payload)
            let v = payload["video"] as? [String: Any]
            debugLine = "bar=\(payload["hasBar"] ?? "?") signIn=\(payload["signInVisible"] ?? "?") path=\(payload["path"] ?? "?") title=\((payload["title"] as? String)?.isEmpty == false ? "yes" : "no") dur=\(v?["duration"] ?? "nil") paused=\(v?["paused"] ?? "nil") artwork=\(payload["artworkSrc"] is String ? "yes" : "no")"
            nowPlaying = NowPlayingParser.parse(payload)
            if let np = nowPlaying { advanceDisplay(np) }
        }
    }
}

/// Avoids the retain cycle between the web view's content controller and the bridge.
private final class WeakHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        target?.userContentController(c, didReceive: m)
    }
}

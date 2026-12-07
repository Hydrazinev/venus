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
    /// Until a song is shown, the background follows the app's own cover.
    @Published private(set) var palette = ArtworkPalette.from(UIImage(named: "DefaultCover"))
    @Published private(set) var artwork: UIImage?
    @Published private(set) var track: TrackDisplay?
    private var gate = TrackDisplayGate()
    /// Last cover fetched; `image == nil` means the fetch failed (treated as ready so we never wait forever).
    private var artworkCache: (url: URL, image: UIImage?)?
    private var loadingURL: URL?

    // Resume where you left off.
    private let resumeStore = ResumeStore()
    private var restored: ResumePoint?              // the remembered record, shown until something plays
    private var pendingResume: ResumePoint?         // being reopened: jump to the saved spot once the page has it
    private var resumeSeeked = false
    private var currentVideoId: String?
    private var currentListId: String?
    private var lastSaved = Date.distantPast
    private var lastSavedPlaying: Bool?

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
        if let point = resumeStore.load() { showRemembered(point) }
    }

    func send(_ command: PlaybackCommand) {
        // Nothing is loaded yet, only the remembered record is on show: playing means reopening it.
        if command == .play, let point = restored { resume(point); return }
        webView.evaluateJavaScript(PlayerScript.javaScript(for: command)) { result, error in
            Diag.log("command \(command) -> \(error.map { "ERROR " + $0.localizedDescription } ?? String(describing: result ?? "nil"))")
        }
    }

    // MARK: Resume where you left off

    /// Shows the last record straight away, paused, with its cover and colors. Nothing plays by itself.
    private func showRemembered(_ point: ResumePoint) {
        restored = point
        nowPlaying = point.asNowPlaying
        track = TrackDisplay(title: point.title, artist: point.artist)
        guard let url = point.artworkURL else { return }
        Task { [weak self] in
            let image = await CoverLoader.shared.image(from: [url])
            guard let self, self.restored == point || self.track?.title == point.title else { return }
            self.artwork = image
            self.palette = ArtworkPalette.from(image)
        }
    }

    /// The needle was put down on the remembered record: reopen the song at the saved spot.
    private func resume(_ point: ResumePoint) {
        guard let url = point.url else { return }
        pendingResume = point
        resumeSeeked = false
        var playing = point.asNowPlaying
        playing.isPlaying = true                       // the needle drops at once; the music follows
        nowPlaying = playing
        webView.load(URLRequest(url: url))
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            guard let self, self.restored == point else { return }
            self.nowPlaying = point.asNowPlaying       // it never started: put the needle back up
            self.pendingResume = nil
        }
    }

    /// While reopening: jump to the saved second once the right song is loaded, then finish.
    private func stepResume(_ np: NowPlaying) {
        guard let target = pendingResume else { return }
        switch ResumeStep.decide(target: target, observedVideoId: currentVideoId, position: np.position,
                                 duration: np.duration, alreadySeeked: resumeSeeked) {
        case .seek(let seconds): send(.seek(seconds)); resumeSeeked = true
        case .done: pendingResume = nil
        case .wait: break
        }
    }

    /// Remembers the song and spot every few seconds, and straight away when you pause or play.
    private func maybeSave(_ np: NowPlaying) {
        guard pendingResume == nil, restored == nil,
              Date().timeIntervalSince(lastSaved) >= 5 || lastSavedPlaying != np.isPlaying,
              let point = ResumePoint.make(from: np, videoId: currentVideoId, listId: currentListId) else { return }
        resumeStore.save(point)
        lastSaved = Date()
        lastSavedPlaying = np.isPlaying
    }

    /// Saves the current spot right now (used when the app goes to the background).
    func saveResumeNow() {
        guard pendingResume == nil, restored == nil, let np = nowPlaying,
              let point = ResumePoint.make(from: np, videoId: currentVideoId, listId: currentListId) else { return }
        resumeStore.save(point)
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
        Diag.log("display: new song committed (cover \(image == nil ? "missing" : "ready"))")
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
        pendingResume = nil
        webView.load(URLRequest(url: item.playURL))
        guard item.kind == .album else { return }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            _ = try? await self?.webView.evaluateJavaScript("document.querySelector('ytmusic-play-button-renderer')?.click()")
        }
    }

    /// Plays one song from an album/playlist; its link keeps the album as the queue.
    func play(_ track: AlbumTrack) {
        pendingResume = nil
        webView.load(URLRequest(url: track.playURL))
    }

    /// Asks the cookie store for its cookies, which makes WebKit flush the sign-in to disk.
    func persistSession() {
        webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { _ in }
    }

    func reload() { webView.load(URLRequest(url: Self.home)) }

    /// Opens Google's sign-in for YouTube Music in this web view (where the sign-in has to live).
    func startSignIn() {
        webView.evaluateJavaScript(SignInLink.readScript) { [weak self] result, _ in
            Task { @MainActor in
                self?.webView.load(URLRequest(url: SignInLink.resolve(found: result as? String)))
            }
        }
    }

    private var lastLogged = Date.distantPast
    private var lastLoggedParsed: Bool?

    /// At most one line a second (or at once when "could read the song" flips), never with a title.
    private func logPayload(_ payload: [String: Any], parsed: NowPlaying?) {
        let flipped = lastLoggedParsed != (parsed != nil)
        guard flipped || Date().timeIntervalSince(lastLogged) >= 1 else { return }
        lastLogged = Date(); lastLoggedParsed = parsed != nil
        let video = payload["video"] as? [String: Any]
        let title = (payload["title"] as? String)?.count ?? -1
        if let layout = payload["layout"] as? [String: Any] { Diag.log("no player bar; page has \(layout)") }
        Diag.log("page: bar=\(payload["hasBar"] ?? "?") src=\(payload["source"] ?? "?") path=\(payload["path"] ?? "?") titleChars=\(title) dur=\(video?["duration"] ?? "nil") "
               + "paused=\(video?["paused"] ?? "nil") hasId=\(payload["videoId"] is String) | "
               + "parsed=\(parsed != nil) restored=\(restored != nil) pending=\(pendingResume != nil) track=\(track != nil) status=\(status)")
    }

    nonisolated func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let payload = message.body as? [String: Any] else { return }
        Task { @MainActor in
            status = BridgeStatus.evaluate(payload)
            let parsed = NowPlayingParser.parse(payload)
            currentVideoId = payload["videoId"] as? String
            currentListId = payload["listId"] as? String
            logPayload(payload, parsed: parsed)
            if parsed != nil { restored = nil; nowPlaying = parsed }
            else if restored == nil { nowPlaying = nil }       // else keep showing the remembered record
            if let np = parsed { advanceDisplay(np); stepResume(np); maybeSave(np) }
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

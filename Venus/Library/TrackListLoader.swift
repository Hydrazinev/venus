import SwiftUI
import WebKit

/// Opens an album or playlist page in its own hidden, signed-in web view and reads the track list.
@MainActor
final class TrackListLoader: NSObject, ObservableObject {
    enum Phase: Equatable { case idle, loading, loaded, failed }

    @Published private(set) var detail: AlbumDetail?
    @Published private(set) var phase: Phase = .idle

    let webView: WKWebView
    private var task: Task<Void, Never>?

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 800, height: 1200), configuration: config)
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
        #if DEBUG
        webView.isInspectable = true      // Safari Web Inspector, development builds only
        #endif
        super.init()
    }

    func load(_ item: LibraryItem) {
        task?.cancel()
        detail = nil
        phase = .loading
        let path = item.kind == .album ? "browse/\(item.id)" : "playlist?list=\(item.id)"
        task = Task { [weak self] in
            guard let self else { return }
            let found = await self.read(URL(string: "https://music.youtube.com/\(path)")!)
            guard !Task.isCancelled else { return }
            self.detail = found
            self.phase = found == nil ? .failed : .loaded
        }
    }

    func close() { task?.cancel(); detail = nil; phase = .idle }

    private static let script = """
    (() => {
      window.scrollTo(0, document.body.scrollHeight);
      const header = document.querySelector('ytmusic-responsive-header-renderer, ytmusic-detail-header-renderer, ytmusic-immersive-header-renderer');
      const img = header && header.querySelector('img');
      const title = header && header.querySelector('.title, h1, yt-formatted-string.title');
      const text = (e, sel) => { const x = e.querySelector(sel); return x ? x.textContent : null; };
      const rows = [...document.querySelectorAll('ytmusic-responsive-list-item-renderer')].map(e => {
        const a = e.querySelector('a[href*="watch?v="]');
        return { index: text(e, '.index, .left-items'), title: text(e, '.title'), subtitle: text(e, '.secondary-flex-columns'),
                 duration: text(e, '.fixed-columns'), href: a ? a.getAttribute('href') : null };
      });
      return { title: title ? title.textContent : null, cover: img ? img.src : null, rows };
    })()
    """

    /// Polls until the number of songs stops growing (up to ~20 s). nil = nothing playable read.
    private func read(_ url: URL) async -> AlbumDetail? {
        webView.load(URLRequest(url: url))
        var best: AlbumDetail?
        var lastCount = -1, stable = 0
        for _ in 0..<20 {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            if Task.isCancelled { return nil }
            guard let raw = try? await webView.evaluateJavaScript(Self.script) as? [String: Any],
                  let parsed = LibrarySource.parseDetail(raw) else { continue }
            best = parsed
            stable = (parsed.tracks.count == lastCount) ? stable + 1 : 0
            lastCount = parsed.tracks.count
            if stable >= 2 { break }
        }
        return best
    }
}

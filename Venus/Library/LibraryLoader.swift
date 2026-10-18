import SwiftUI
import WebKit

/// Reads the user's playlists/albums from the Library pages using a second, hidden web view
/// that shares the signed-in data store. A separate web view is used so the one that is
/// playing music is never navigated away.
@MainActor
final class LibraryLoader: NSObject, ObservableObject {
    enum Phase: Equatable { case idle, loading, loaded, failed }

    /// Starts with the last saved recommendations, so "For you" is never empty after the first run.
    @Published private(set) var shelves: [HomeShelf] = ShelfCache().load()
    @Published private(set) var playlists: [LibraryItem] = []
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

    /// Called each time the library opens: refreshes the recommendations, but never restarts a load
    /// that is still running. Old shelves stay on screen until the new ones arrive.
    func refresh() {
        guard Self.shouldStartRefresh(phase: phase) else { return }
        reload()
    }

    nonisolated static func shouldStartRefresh(phase: Phase) -> Bool { phase != .loading }

    func reload() {
        task?.cancel()
        phase = .loading
        task = Task { [weak self] in
            guard let self else { return }
            let home = await self.poll("https://music.youtube.com/", script: Self.shelvesScript)
            guard !Task.isCancelled else { return }
            if let home {
                let fresh = LibrarySource.parseShelves(home)
                if !fresh.isEmpty { self.shelves = fresh; ShelfCache().save(fresh) }      // keep the old list if this one is empty
            }
            // A failed refresh is only an error when there is nothing to show.
            self.phase = (home == nil && self.shelves.isEmpty) ? .failed : .loaded
            let rows = await self.poll("https://music.youtube.com/library/playlists", script: Self.rowsScript)
            guard !Task.isCancelled else { return }
            if let rows { self.playlists = LibrarySource.parse(rows, kind: .playlist) }
        }
    }

    /// Recommendation shelves on the home page: header + the cards/rows inside each.
    static let shelvesScript = """
    (() => {
      window.scrollTo(0, document.body.scrollHeight);
      const link = 'a[href*="watch?v="], a[href*="playlist?list="], a[href*="browse/"]';
      return [...document.querySelectorAll('ytmusic-carousel-shelf-renderer, ytmusic-shelf-renderer')].map(sh => {
        const head = sh.querySelector('.header .title, ytmusic-carousel-shelf-basic-header-renderer .title, #header .title, h2');
        const rows = [...sh.querySelectorAll('ytmusic-two-row-item-renderer, ytmusic-responsive-list-item-renderer')].map(e => {
          const a = e.querySelector(link); const img = e.querySelector('img');
          const t = e.querySelector('.title, yt-formatted-string.title');
          const s = e.querySelector('.subtitle, .secondary-flex-columns');
          return { title: t ? t.textContent.trim() : null, subtitle: s ? s.textContent.trim() : null,
                   href: a ? a.getAttribute('href') : null, img: img ? img.src : null };
        });
        return { title: head ? head.textContent.trim() : null, rows };
      });
    })()
    """

    private static let rowsScript = """
    (() => {
      window.scrollTo(0, document.body.scrollHeight);
      return [...document.querySelectorAll('ytmusic-two-row-item-renderer')].map(e => {
        const a = e.querySelector('a[href]'); const img = e.querySelector('img');
        const t = e.querySelector('.title'); const s = e.querySelector('.subtitle');
        return { title: t ? t.textContent.trim() : null, subtitle: s ? s.textContent.trim() : null,
                 href: a ? a.getAttribute('href') : null, img: img ? img.src : null };
      });
    })()
    """

    /// Loads a page and polls its script until the number of rows stops growing (up to ~20 s).
    /// Returns nil when nothing could be read.
    private func poll(_ url: String, script: String) async -> [[String: Any]]? {
        webView.load(URLRequest(url: URL(string: url)!))
        var best: [[String: Any]]? = nil
        var stable = 0, lastCount = -1
        for _ in 0..<45 {                                   // checks every 0.4 s, up to ~18 s
            try? await Task.sleep(nanoseconds: 400_000_000)
            if Task.isCancelled { return nil }
            guard let rows = try? await webView.evaluateJavaScript(script) as? [[String: Any]] else { continue }
            // Shelves report their inner row count; flat lists count one per entry.
            let count = rows.reduce(0) { total, entry in total + ((entry["rows"] as? [Any])?.count ?? 1) }
            if !rows.isEmpty { best = rows }
            stable = (count == lastCount && !rows.isEmpty) ? stable + 1 : 0
            lastCount = count
            if stable >= 3 { break }                        // unchanged for ~1.2 s: done
        }
        return best ?? (lastCount == 0 ? [] : nil)
    }
}

import SwiftUI
import WebKit

/// Searches YouTube Music through its own hidden, signed-in web view: opens the search page,
/// presses the "Songs" filter, and reads the song rows. Own web view so it never touches the
/// one that is playing or the one loading the library.
@MainActor
final class SearchLoader: NSObject, ObservableObject {
    enum Phase: Equatable { case idle, loading, loaded, failed }

    @Published private(set) var results: [LibraryItem] = []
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

    func search(_ query: String) {
        task?.cancel()
        guard let url = MusicURL.search(query) else { results = []; phase = .idle; return }
        phase = .loading
        task = Task { [weak self] in
            guard let self else { return }
            let found = await self.run(url)
            guard !Task.isCancelled else { return }
            self.results = found ?? []
            self.phase = found == nil ? .failed : .loaded
        }
    }

    func clear() { task?.cancel(); results = []; phase = .idle }

    private static let clickSongsChip = """
    (() => {
      const chip = [...document.querySelectorAll('ytmusic-chip-cloud-chip-renderer')].find(c => c.textContent.trim() === 'Songs');
      if (chip) { chip.click(); return true; }
      return false;
    })()
    """

    /// nil = could not read the page; [] = read it, no songs.
    private func run(_ url: URL) async -> [LibraryItem]? {
        webView.load(URLRequest(url: url))
        // 1. Wait for the filter chips, then press "Songs" (up to ~12 s).
        var clicked = false
        for _ in 0..<24 {
            try? await Task.sleep(nanoseconds: 500_000_000)
            if Task.isCancelled { return nil }
            if (try? await webView.evaluateJavaScript(Self.clickSongsChip)) as? Bool == true { clicked = true; break }
        }
        guard clicked else { return nil }
        // 2. Read the song rows until the count stops growing (up to ~10 s).
        var best: [LibraryItem]? = nil
        var lastCount = -1, stable = 0
        for _ in 0..<20 {
            try? await Task.sleep(nanoseconds: 500_000_000)
            if Task.isCancelled { return nil }
            guard let raw = try? await webView.evaluateJavaScript(LibraryLoader.shelvesScript) as? [[String: Any]] else { continue }
            let songs = LibrarySource.parseShelves(raw).flatMap(\.items).filter { $0.kind == .song }
            if !songs.isEmpty { best = Array(songs.prefix(40)) }
            stable = (songs.count == lastCount && !songs.isEmpty) ? stable + 1 : 0
            lastCount = songs.count
            if stable >= 3 { break }
        }
        return best ?? []
    }
}

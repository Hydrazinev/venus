import Foundation

/// JavaScript sent to the music.youtube.com page. Selectors are the ones recorded in
/// docs/superpowers/notes/ytmusic-observations.md.
enum PlayerScript {
    static func javaScript(for command: PlaybackCommand) -> String {
        switch command {
        case .play:
            return click(button: "#play-pause-button", when: "v.paused")
        case .pause:
            return click(button: "#play-pause-button", when: "!v.paused")
        case .next:
            return click(button: ".next-button", when: "true")
        case .previous:
            return click(button: ".previous-button", when: "true")
        case .seek(let t):
            let safe = t.isFinite ? max(t, 0) : 0
            return "(() => { const v = document.querySelector('video'); if (v) v.currentTime = \(safe); })()"
        }
    }

    private static func click(button: String, when condition: String) -> String {
        """
        (() => {
          const v = document.querySelector('video') || { paused: true };
          const b = document.querySelector('ytmusic-player-bar \(button)');
          if (b && (\(condition))) b.click();
        })()
        """
    }

    /// Makes the page believe it is always visible, so it does not pause itself when the
    /// web view is covered by the turntable or the app is in the background. Injected at
    /// document start, before the page's own scripts run.
    static let keepVisible = """
    (() => {
      if (location.hostname !== 'music.youtube.com') { return; }
      Object.defineProperty(document, 'hidden', { configurable: true, get: () => false });
      Object.defineProperty(document, 'visibilityState', { configurable: true, get: () => 'visible' });
      window.addEventListener('visibilitychange', e => e.stopImmediatePropagation(), true);
      document.addEventListener('visibilitychange', e => e.stopImmediatePropagation(), true);
    })()
    """

    /// Posts the player state to the native side twice a second.
    static let stateObserver = """
    (() => {
      if (location.hostname !== 'music.youtube.com') { return; }
      if (window.__venusObserver) return;
      const txt = el => el ? el.textContent.trim() : null;
      const post = () => {
        const bar = document.querySelector('ytmusic-player-bar');
        const v = document.querySelector('video');
        const q = s => bar && bar.querySelector(s);
        const img = q('img.image');
        const payload = {
          hasBar: !!bar,
          path: location.pathname,
          videoId: new URLSearchParams(location.search).get('v'),
          listId: new URLSearchParams(location.search).get('list'),
          signInVisible: !!document.querySelector('a[href*="accounts.google.com/ServiceLogin"]'),
          title: txt(q('.title')),
          byline: txt(q('.byline')),
          artworkSrc: img ? img.src : null,
          video: v ? { currentTime: v.currentTime, duration: v.duration, paused: v.paused } : null
        };
        window.webkit.messageHandlers.venus.postMessage(payload);
      };
      window.__venusObserver = setInterval(post, 250);
    })()
    """
}

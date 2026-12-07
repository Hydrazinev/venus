import Foundation

/// JavaScript sent to the music.youtube.com page. Selectors are the ones recorded in
/// docs/superpowers/notes/ytmusic-observations.md.
enum PlayerScript {
    static func javaScript(for command: PlaybackCommand) -> String {
        switch command {
        case .play:
            return click(button: "#play-pause-button", when: "v.paused", withoutButton: "v.play()")
        case .pause:
            return click(button: "#play-pause-button", when: "!v.paused", withoutButton: "v.pause()")
        case .next:
            return click(button: ".next-button, [aria-label=\"Next\"]", when: "true",
                         withoutButton: "if (isFinite(v.duration)) v.currentTime = v.duration")   // the queue moves on by itself
        case .previous:
            return click(button: ".previous-button, [aria-label=\"Previous\"]", when: "true",
                         withoutButton: "v.currentTime = 0")                                       // restart, as the real button does after 3 s
        case .seek(let t):
            let safe = t.isFinite ? max(t, 0) : 0
            return "(() => { const v = document.querySelector('video'); if (!v) return 'no-video'; v.currentTime = \(safe); return 'seeked'; })()"
        }
    }

    /// Presses the button inside the player bar. When this page has no player bar (some layouts leave it out),
    /// next and previous press the exact "Next" / "Previous" buttons anywhere on the page (a song's own name can
    /// never match those labels), and if there are none either, the video itself is driven.
    private static func click(button: String, when condition: String, withoutButton fallback: String? = nil) -> String {
        let parts = button.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let scoped = parts.map { "ytmusic-player-bar " + $0 }.joined(separator: ", ")
        let anywhere = parts.filter { $0.hasPrefix(".") || $0.hasPrefix("[aria-label") }.joined(separator: ", ")
        let lookup = !anywhere.isEmpty
            ? "document.querySelector('\(scoped)') || document.querySelector('\(anywhere)')"
            : "document.querySelector('\(scoped)')"
        let noButton = fallback.map { "{ if (\(condition)) { \($0); return 'video'; } return 'skipped'; }" } ?? "return 'no-button';"
        return """
        (() => {
          const v = document.querySelector('video') || { paused: true, play() {}, pause() {} };
          const b = \(lookup);
          if (!b) \(noButton)
          if (!(\(condition))) return 'skipped';
          b.click();
          return 'clicked';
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
        // Some page layouts have no player bar. YouTube Music always fills in the media session (the same
        // thing the lock screen shows), so the song is read from there when the bar is missing.
        const ms = navigator.mediaSession && navigator.mediaSession.metadata;
        let title = txt(q('.title')), byline = txt(q('.byline')), art = img ? img.src : null, source = 'bar';
        if (!title && ms && ms.title) {
          const arts = Array.from(ms.artwork || []).sort((a, b) => (parseInt(b.sizes) || 0) - (parseInt(a.sizes) || 0));
          title = ms.title; byline = ms.artist || ''; art = arts.length ? arts[0].src : null; source = 'media';
        }
        let layout = null;
        if (!bar && Date.now() - (window.__venusLayoutAt || 0) > 5000) {      // what is on this page instead, for diagnosis
          window.__venusLayoutAt = Date.now();
          layout = {
            tags: Array.from(new Set(Array.from(document.querySelectorAll('*')).map(e => e.tagName.toLowerCase())
              .filter(t => /^(ytmusic|ytm)-/.test(t) && /player|control|bar|mini|play|transport/.test(t)))).slice(0, 14),
            labels: Array.from(new Set(Array.from(document.querySelectorAll('[aria-label]')).map(e => e.getAttribute('aria-label'))
              .filter(a => /^(play|pause|next|previous|skip.*|.*player.*)$/i.test(a)))).slice(0, 12)
          };
        }
        const payload = {
          hasBar: !!bar,
          source,
          layout,
          path: location.pathname,
          videoId: new URLSearchParams(location.search).get('v'),
          listId: new URLSearchParams(location.search).get('list'),
          signInVisible: !!document.querySelector('a[href*="accounts.google.com/ServiceLogin"]'),
          title,
          byline,
          artworkSrc: art,
          video: v ? { currentTime: v.currentTime, duration: v.duration, paused: v.paused } : null
        };
        window.webkit.messageHandlers.venus.postMessage(payload);
      };
      window.__venusObserver = setInterval(post, 250);
    })()
    """
}

# YouTube Music page observations (music.youtube.com)

Source: REA `inspect_web_page` (passive, no JS evaluation) against a signed-in Chrome 155 tab on 2026-10-17, via loopback CDP. Only page structure is recorded here; no account data, playlist names, or listening history.

Evidence IDs: list_browser_targets `ev_c21b08c1…` (free account, home), `ev_49fc3b6a…` (Premium, home), `ev_bb6bb387…` (Premium, playing).

## Observed
- Player elements exist in the DOM at all times: `ytmusic-player-page`, `ytmusic-player`, `ytmusic-player-bar`, `ytmusic-player-queue`, and a standard HTML `<video>` inside `ytmusic-player`.
- Idle (nothing loaded): `ytmusic-player-bar` has the `inert` attribute; only "Play" buttons exist (no "Pause"); `<video>` has no `src`.
- Playing: `ytmusic-player-bar` no longer has `inert`, gains `player-page-open`; `<video>` gains a `src` attribute; a "Pause" button appears.
- Accessible button names while playing: Previous, Next, Pause/Play, Shuffle, "Repeat off" (name changes with `repeat-mode`), Mute, Like, Dislike, Song, Video (Song/Video switch). One slider named "Volume" (0–100). No progress slider was exposed in the accessibility tree.
- Page URL while a track plays: `/watch?v=<videoId>&list=<id>`; document title is `<Track title> | YouTube Music`.
- Premium account capture: `ytmusic-player` carries `has-av-switcher` (absent in the free-account capture).
- Library items on home are links whose accessible names look like `Play <name> Action menu`.

## Observed via read-only CDP `Runtime.evaluate` (2026-10-17, Premium, track playing)
- Title: `ytmusic-player-bar .title` (a `yt-formatted-string`), plain text.
- Byline: `ytmusic-player-bar .byline`, text shaped `Artist1 & Artist2 • Album • Year`; artist names are `<a>` children.
- Artwork: `ytmusic-player-bar img.image`, `src` is an `https://yt3.googleusercontent.com/...=w60-h60-l90-rj` thumbnail (size is encoded in the URL suffix).
- `<video>`: `currentTime` (seconds, float), `duration` (seconds), `paused` (bool); `src` is a `blob:` URL.
- Time text: `.time-info` reads `m:ss / m:ss`. Progress: `#progress-bar` is a `tp-yt-paper-slider` with `aria-valuenow`/`aria-valuemax` in whole seconds.
- Controls: `#play-pause-button` (title/aria-label `Pause` while playing), `.next-button`, `.previous-button`. Bar `aria-label` is `Player bar`.

- Sign-in link (observed 2026-12-07, signed out, desktop Chromium): the header's "Sign in" is `a[href*="accounts.google.com/ServiceLogin"]` with `ltmpl=music&service=youtube&passive=true&continue=https://www.youtube.com/signin?action_handle_signin=true&app=desktop&next=https://music.youtube.com/`. Opening it lands on Google's `v3/signin/identifier` (email) step. Venus's welcome screen reads this link from the page and falls back to a saved copy (`SignInLink`).

## Inferred (not yet confirmed)
- `has-av-switcher` / Song–Video switch is Premium-related.
- Artwork can be upscaled by editing the `=w60-h60` size suffix (not yet verified).

## Observed on the real iPad (iPadOS 27.0.1, free Apple ID, 2026-10-17)
- Google sign-in works inside the app's WKWebView (Safari-style user agent); session survives relaunch.
- The page pauses itself when its web view is shrunk/hidden; keeping the web view full-size behind the UI plus masking `document.hidden`/`visibilityState` (PlayerScript.keepVisible) fixed it.
- Playback continues with the iPad locked (owner-reported, Premium account, `UIBackgroundModes: audio`, AVAudioSession `.playback`).
- Real title, artist, 600px cover art and play state reach the turntable.

## Not yet known
- How ads appear in the bar.
- Library/albums data source for the carousel.

<img src="docs/images/app-icon-256.png" width="96" align="right" alt="Venus icon">

# Venus

**A vinyl record player for your iPad that plays your own YouTube Music account.** Pick a song and it turns into a spinning record whose color, texture and backdrop come from the album cover. Drop the needle to play, swipe the record to change songs, and turn it by hand to move through the song.

<p align="center"><img src="docs/images/turntable-tour.gif" width="640" alt="Flick the record and the next song rolls in: the whole screen changes to its own colors"></p>

<p align="center">
  <img src="docs/images/ipad-wildflower.jpg" width="49%" alt="Venus on iPad playing Wildflower by Billie Eilish: a dark blue cover gives a bold blue record on an olive sunburst background">
  <img src="docs/images/ipad-hate-that-i-made-you-love-me.jpg" width="49%" alt="Venus on iPad playing hate that i made you love me by Ariana Grande: a black-and-white cover gives a white record on a green background">
</p>
<p align="center"><sub>On a real iPad with YouTube Music: the label and background take their colors from each cover. The GIF above is cut from the project's demo film.</sub></p>

> Built with AI assistance (Claude Code) under my direction. The design decisions below are mine to explain; the code was written with help, reviewed, and covered by tests.

## What it does

- **A record that follows the cover.** Colorful covers give a splatter record in the cover's own colors, dark covers give smoky black marble, light covers give white marble. The background is a gradient picked from the cover's strongest colors.
- **Play it like a turntable.** Tap the tonearm to drop or lift the needle. The platter eases up to speed and coasts to a stop. A quick flick changes the song; a slow turn with your finger scrubs through it.
- **Song changes look physical.** The record and its sleeve roll out and the next ones roll in. The title waits until the new cover and colors are ready, so you never see a new title on the old cover.
- **Your YouTube Music, not a copy.** "For you" recommendations, your playlists, album and playlist song lists, and search, all read from your own signed-in account. Recommendations are kept between launches so the library opens instantly.
- **Picks up where you left off.** Reopen the app and the last song is on the turntable at the same position.
- **Keeps playing** with the iPad locked.

## How it works

YouTube Music has no public API for playback. Venus hosts **music.youtube.com in a signed-in `WKWebView`** that stays underneath the native SwiftUI interface. A small script injected into the page reads what is playing and clicks the page's own controls. YouTube Music Premium does the actual audio, which is why background play and ad-free listening work.

```
Venus/App/         RootView: one long-lived web view under the native screens, plus a demo mode
Venus/Player/      MusicBridge (the web view and its message channel), PlayerScript (the injected JavaScript),
                   now-playing parser, display gate, resume store, diagnostics
Venus/Turntable/   Record, tonearm, spin physics, flick vs. turn gestures, the record-and-sleeve roll
Venus/Library/     "For you", playlists, song lists and search, each read by its own hidden web view
Shared/            Cover colors to record style and background
VenusTests/        213 XCTest tests
scripts/           One-command install (bootstrap.sh, install.sh) and re-signing every 7 days (refresh-ipad.sh, an hourly LaunchAgent)
```

**Flow for a swipe:** finger lifts → flick or turn? (distance, direction and time) → `next` command → injected script clicks the page's Next button (or drives the video) → the page reports the new song every 250 ms → the display gate waits for its cover → cover colors → record style and backdrop → roll animation.

## Decisions worth discussing

- **Drive the real web player, don't fake an API.** Calling YouTube Music's private endpoints directly would mean handling sign-in, streaming and Premium checks myself, and would break just as often. Hosting the real site means playback, sign-in and Premium all behave exactly as Google built them. The cost is that the page can change at any time, so every selector is recorded in [docs](docs/superpowers/notes/ytmusic-observations.md) as observed or inferred. Parsers return nothing instead of crashing, and the app shows "couldn't read the page" instead of guessing.
- **One web view that never leaves the screen.** A web view that is shrunk, hidden or detached makes the page pause its audio. The player's web view therefore stays full-size, under an opaque layer, for the app's whole life. Library, song lists and search each use a separate hidden web view, so browsing never interrupts what is playing.
- **The page is the source of truth.** The turntable never assumes a command worked. It only changes when the page reports a new song. This is what exposed a real bug: on iPad, YouTube Music serves a touch layout with no player bar, so the Next button doesn't exist. The script now looks for the exact "Next" button anywhere on the page, and if there is none, drives the video itself: jumping to its end lets the queue move on, and reads the song from the page's media session.
- **Telling a flick from a turn.** A swipe on the record and a hand-turn look identical for the first moment. The gesture is classified when the finger lifts: under 0.45 s, at least 80 points and mostly sideways means "change song"; anything else was a turn and becomes a seek.
- **No mismatched frames.** The page reports a new title before its cover, and sometimes still reports the old cover's address. A small state machine holds the new title until the cover is ready (or up to 1.5 s), then switches title, cover and colors together.
- **Living with free signing.** A free Apple ID signs apps for 7 days, counted from when Apple issues the profile, not from the install. Reinstalling with a cached profile does not extend it, which I learned when the app expired. [`refresh-ipad.sh`](scripts/refresh-ipad.sh) sets the cached profiles aside to force a fresh one, rebuilds, reinstalls over cable or Wi-Fi, records the real expiry, and notifies the Mac if the iPad can't be reached.

## Testing

213 XCTest tests cover the logic that can be tested without a device: the now-playing parser, the injected script's commands, the display gate, gesture classification, spin physics, resume, cover colors to record style, library parsing and the privacy rules (which hosts covers may be loaded from). The UI was checked by hand on a real iPad, and `-demo` launch arguments preview the turntable without YouTube Music (`-demoTour YES` plays through three made-up songs, which is how the GIF above was recorded).

```bash
xcodebuild test -scheme Venus -destination 'platform=iOS Simulator,name=iPad Pro 11-inch (M5)'
```

## Known limits

- **Unofficial.** It reads YouTube Music's website, so it can stop working whenever YouTube changes the site.
- **iPad only**, iPadOS 17 or newer. You need your own YouTube Music account; Premium is recommended.
- **Not on the App Store.** It is built on your Mac with Xcode and a free Apple ID (one command, above), and must be refreshed every 7 days. The installer can set that up to happen automatically.

## Install

You need a Mac, an iPad (iPadOS 17+) with its cable, and a free Apple ID. Paste this into Terminal:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Hydrazinev/venus/main/scripts/bootstrap.sh)"
```

It walks you through everything and waits while you do each step:

1. **Xcode.** If it is missing, the Mac App Store opens. Install it (free) and open it once.
2. **Download.** The project goes into `~/venus`.
3. **Apple ID.** If Xcode isn't signed in yet, it asks you to sign in. Your team ID and a unique app id are then set up for you.
4. **iPad.** Plug it in, tap Trust, and turn on Developer Mode when it asks.
5. **Build and install.** It builds Venus, installs it, and opens it. The first time, you trust your Apple ID on the iPad.
6. **Optional.** It can refresh Venus automatically, because a free Apple ID signs apps for only 7 days.

Run the same command again any time to update or reinstall. Manual steps and fixes for common problems: [docs/INSTALL.md](docs/INSTALL.md).

## Privacy

Venus talks only to YouTube Music and Google's picture servers. There is no analytics, tracking or third-party code. The injected script runs only on `music.youtube.com` and reads only the song title, artist, cover and position, which a test guards. Details: [docs/PRIVACY.md](docs/PRIVACY.md).

## Stack

Swift, SwiftUI, WebKit, AVFoundation, XCTest, XcodeGen. Shell scripts and a LaunchAgent for re-signing.

## Notices

- Not made by or connected to YouTube, Google or MD Vinyl. The look is inspired by MD Vinyl and recreated from scratch; none of its code or assets are used.
- Please don't publish this app under a name that suggests it comes from YouTube, Google or MD Vinyl. It is meant for your own use, with your own account.

## License

Code: [MIT](LICENSE).

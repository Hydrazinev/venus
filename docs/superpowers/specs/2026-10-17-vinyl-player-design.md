# Vinyl Player for iPad (personal MD Vinyl–style app) — Design

Status: DRAFT, awaiting approval. Nothing is built yet.

## Intent
A personal iPad app, inspired by MD Vinyl, that turns the iPad into a virtual record player for the owner's own YouTube Music Premium account. The owner loves MD Vinyl's look and feel ("everything in it") but does not want Spotify/Apple Music. It is for personal use and for sharing source with a few friends who also have Macs.

## Goals
- Native iPadOS app (Swift/SwiftUI, Xcode), installed free via a personal Apple ID.
- Virtual turntable: spinning vinyl with album art as the label, tonearm/needle; dropping the needle starts playback, lifting it pauses.
- Playback from YouTube Music via a signed-in embedded player (music.youtube.com in a WKWebView); the app reads now-playing state (title, artist, art, position) and sends play/pause/next/previous/seek.
- Library/search/queue screens good enough to pick music (playlists, liked songs, search) — scope detail in plan.
- Home screen widgets (WidgetKit): standard, extra-large, and "Now Spinning" (album art on a spinning-look record; WidgetKit cannot animate continuously, so spin is approximated — my call).
- Themes: custom colors, vinyl textures (e.g. solid, split/"yolk"-style), random style.
- Shareable short video clip of the spinning record (export to Photos/Share sheet).
- Shareable with friends by giving them the Xcode project (GitHub repo or zip).

## Non-goals
- App Store / TestFlight distribution (needs paid account; also likely against YouTube terms).
- Spotify or Apple Music support.
- Copying MD Vinyl's code, binary, or assets. No decompiling or decrypting MD Vinyl.
- iPhone layout (iPad first; iPhone only if free).

## Anti-goals
- Something that looks right but cannot reliably play music.
- Hard-to-maintain scraping that breaks silently.

## Constraints
- Zero cost: free Apple ID means the app must be re-installed from Xcode every 7 days; free accounts limit entitlements (no App Groups on some setups — widgets need shared data; this must be verified early, see Risks).
- Xcode is not installed on the owner's Mac (only Command Line Tools); owner must install it (free, ~10 GB) before anything can be built or run.
- YouTube Music has no official playback API; the approach is unofficial and may break when YouTube changes its site.
- Each friend needs their own YouTube Music Premium account.

## Decisions by the owner
- iPad, personal use, free Apple ID, no payments.
- YouTube Music (Premium) as the source.
- Friends get the app by sharing the project and building it themselves (they have Macs).
- Use REA to make the YouTube Music integration accurate; recreate MD Vinyl's look from public sources and the owner's screenshots.

## My calls (not yet confirmed by owner)
- Embedded-player route over a "companion" route.
- Background/locked-screen playback: best effort, tested early; not promised.
- Widgets show a stylized static or periodically refreshed record, not true continuous spin.
- SwiftUI, iPadOS 17+ (adjust to the owner's iPad version).

## Risks / early spikes
1. Can audio keep playing in WKWebView with the screen locked? (Spike first.)
2. Can the web player be signed in and driven reliably (state read-out, controls)? Use REA browser tools on music.youtube.com to observe the real page structure and events (needs REA MCP loaded after restart).
3. Do widgets get now-playing data without a paid account (App Groups)? Spike first.
4. Video clip export: render the record animation offscreen to MP4.

## Design reference
Public sources only: MD Vinyl App Store listing (features, widget types, themes, vinyl textures, artist share cards), the Apptisan write-up, the owner's screenshots. Exact spin speed, needle animation and layout to be matched from screenshots the owner provides.

## Visual reference from owner's screenshots (2026-10-17)
- Now playing: album sleeve at left with the record sliding out; label shows title and artist; tonearm on a pivot base at top right; screen gradient derived from album art colors.
- Textures seen: pink-and-black splatter, translucent black marble.
- Library: 3D row of standing album sleeves with spine titles, Albums/Playlists toggle, search, menu, bottom mini player with queue button.
- Look recreated only; no text, assets or code taken from MD Vinyl (e.g. its label ring credits are not reproduced).

## Left to the builder
Screen layout details, animation timing, data model, file structure, test approach.

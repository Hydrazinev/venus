# Vinyl Player for iPad Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A free, sideloaded SwiftUI iPad app with a virtual turntable that plays the owner's YouTube Music Premium account, with themes, widgets and shareable spinning-record clips.

**Architecture:** One iPad app target hosting a signed-in `WKWebView` of music.youtube.com (the "player host"). A `MusicBridge` reads now-playing state from the page and sends commands via injected JavaScript. SwiftUI turntable UI is driven by a `TurntableState` model fed from the bridge. A WidgetKit extension renders snapshots of the same state.

**Tech Stack:** Swift 5.9+, SwiftUI, WebKit, AVFoundation, WidgetKit, XCTest, XcodeGen (generates the `.xcodeproj` from `project.yml`). iPadOS 17+ (confirm with owner's iPad).

**Spec:** `docs/superpowers/specs/2026-10-17-vinyl-player-design.md`

> **Scope changes (2026-10-18):** the owner dropped Task 7 (themes), Task 8 (widgets) and Task 9 (video clips). Task 6 grew into "For you" recommendations, playlists, song lists and search. Task 10 became the README. See `CLAUDE.md` for the current scope.

## Global Constraints

- Free Apple ID only; no paid-account features (no TestFlight, no App Store).
- Source must be shareable: friends with Macs build it in Xcode with their own Apple ID.
- No MD Vinyl code, binaries or assets; look recreated from public sources and owner screenshots.
- YouTube Music (Premium, signed in by the user inside the app) is the only music source.
- iPad first; Xcode must be installed (currently only Command Line Tools are present).

## Review Focus

- Signed-out / expired session: app shows a sign-in prompt, not a blank record.
- YouTube changes its page: parser returns nil and UI shows "unable to read player", never crashes.
- Ad or non-track item playing (no art/title): record shows placeholder label, keeps sane state.
- Very long titles / missing album art / non-Latin text render without layout break.
- Widget with no data (first launch or no shared storage): shows placeholder, not an empty box.

---

### Task 1: Prerequisites and project scaffold

**Files:**
- Create: `project.yml`, `Venus/App/VenusApp.swift`, `Venus/App/RootView.swift`, `VenusWidget/VenusWidget.swift`, `VenusTests/SmokeTests.swift`, `.gitignore`

**Interfaces:**
- Produces: targets `Venus` (app), `VenusWidget` (widget extension), `VenusTests` (unit tests); `RootView: View`.

- [ ] **Step 1:** Owner installs the latest Xcode from the Mac App Store (the iPad runs iPadOS 27.0.1, so Xcode must support iPadOS 27 devices; if the App Store version needs a newer macOS than the Mac has, stop and tell the owner), opens it once to accept the license; run `sudo xcode-select -s /Applications/Xcode.app` and `xcodebuild -version` — expect a version line.
- [ ] **Step 2:** `brew install xcodegen` (if Homebrew is absent, stop and ask the owner).
- [ ] **Step 3:** Write `project.yml` with the three targets, bundle id `com.example.venus`, deployment target iPadOS 17, devices iPad. Write minimal `RootView` showing "Vinyl Player".
- [ ] **Step 4:** Write `SmokeTests.testAppModuleLoads` asserting `RootView()` initializes. Run `xcodegen && xcodebuild test -scheme Venus -destination 'platform=iOS Simulator,name=iPad Pro 11-inch (M5)'` — expect PASS.
- [ ] **Step 5:** `git init`, commit. Owner runs the app on the real iPad once (Developer Mode on, Apple ID signing) to prove the sideload path.

### Task 2: Spike — YouTube Music player host (go/no-go)

**Files:**
- Create: `Venus/Player/PlayerHostView.swift`, `docs/superpowers/notes/ytmusic-observations.md`

**Interfaces:**
- Produces: `struct PlayerHostView: UIViewRepresentable` exposing `WKWebView` with persistent `WKWebsiteDataStore.default()`; desktop user agent set.

- [ ] **Step 1:** Restart Claude Code so REA tools load. With the owner signed in to music.youtube.com in a browser, use REA browser tools (`list_browser_targets`, `capture_browser_scenario`) to record: the `<video>`/player-bar DOM, element selectors and events for title, artist, artwork, position, duration, play/pause state, and the play/next/previous/seek controls. Save findings with Evidence IDs in the notes file. Mark each item observed vs inferred.
- [ ] **Step 2:** Implement `PlayerHostView`; owner signs in once inside the app; verify the session survives an app relaunch.
- [ ] **Step 3:** Background test on the real iPad: set `UIBackgroundModes: audio`, `AVAudioSession` category `.playback`; play a track, lock the screen, wait 2 minutes. Record result (plays / stops) in the notes file.
- [ ] **Step 4:** Decision recorded in the notes: if sign-in or control fails, stop and return to the owner. If background play fails, continue and document "foreground only".

### Task 3: Now-playing model and parser

**Files:**
- Create: `Venus/Player/NowPlaying.swift`, `Venus/Player/NowPlayingParser.swift`, `VenusTests/NowPlayingParserTests.swift`, `VenusTests/Fixtures/*.json`

**Interfaces:**
- Produces: `struct NowPlaying: Equatable, Codable { title: String; artist: String; artworkURL: URL?; position: TimeInterval; duration: TimeInterval; isPlaying: Bool }`; `enum NowPlayingParser { static func parse(_ json: [String: Any]) -> NowPlaying? }`.

- [ ] **Step 1:** Write tests: `testParsesNormalTrack`, `testMissingArtworkYieldsNilURL`, `testMissingTitleReturnsNil`, `testNonLatinTitlePreserved`, `testAdPlayingReturnsNil`. Fixtures are real page payloads from Task 2 notes.
- [ ] **Step 2:** Run — expect FAIL (types undefined).
- [ ] **Step 3:** Implement per the signatures above.
- [ ] **Step 4:** Run — expect PASS. Commit.

### Task 4: Music bridge (read state, send commands)

**Files:**
- Create: `Venus/Player/MusicBridge.swift`, `Venus/Player/PlayerScript.swift`, `VenusTests/PlayerScriptTests.swift`

**Interfaces:**
- Consumes: `NowPlayingParser`, `PlayerHostView`.
- Produces: `enum PlaybackCommand { case play, pause, next, previous, seek(TimeInterval) }`; `enum PlayerScript { static func javaScript(for: PlaybackCommand) -> String; static let stateObserver: String }`; `@MainActor final class MusicBridge: ObservableObject { @Published var nowPlaying: NowPlaying?; @Published var status: Status; func send(_ cmd: PlaybackCommand) }`; `enum Status { case signedOut, ready, unreadable }`.

- [ ] **Step 1:** Write `PlayerScriptTests`: each command's script contains the selector recorded in Task 2 notes; `seek(12.5)` embeds `12.5`; seek with negative value clamps to 0.
- [ ] **Step 2:** Run — FAIL. Implement `PlayerScript`; run — PASS.
- [ ] **Step 3:** Implement `MusicBridge` using `WKScriptMessageHandler` to receive observer posts, calling the parser; set `status = .unreadable` when parsing fails for 5 s while the page is loaded, `.signedOut` when the sign-in page is detected.
- [ ] **Step 4:** Manual check on iPad: play/pause/next from a debug button row updates `nowPlaying`. Commit.

### Task 5: Turntable state and UI

**Files:**
- Create: `Venus/Turntable/TurntableState.swift`, `RecordView.swift`, `TonearmView.swift`, `TurntableScreen.swift`, `VenusTests/TurntableStateTests.swift`

**Interfaces:**
- Consumes: `MusicBridge`, `NowPlaying`.
- Produces: `struct TurntableState { var needleDown: Bool; var isSpinning: Bool; mutating func dropNeedle() -> PlaybackCommand?; mutating func liftNeedle() -> PlaybackCommand?; mutating func apply(_ np: NowPlaying?) }`.

- [ ] **Step 1:** Write tests: `testDropNeedleReturnsPlay`, `testLiftNeedleReturnsPause`, `testApplyPlayingSetsSpinningAndNeedleDown`, `testApplyNilStopsSpinning`, `testDropNeedleWhenAlreadyDownReturnsNil`.
- [ ] **Step 2:** Run — FAIL; implement; run — PASS.
- [ ] **Step 3:** Build `RecordView` (album art as center label, continuous rotation at 33⅓ rpm ≈ 1.8 s/rev, pauses smoothly), `TonearmView` (draggable; drop to start), `TurntableScreen` composing them with title/artist and bottom controls. Placeholder label when art is nil; long titles truncate with marquee-free single-line tail. Compare against owner screenshots and adjust spin speed and needle animation.
- [ ] **Step 4:** Commit.

### Task 6: Library carousel, search, mini player, sign-in flow

Design reference (owner's MD Vinyl screenshots, 2026-10-17): library is a 3D row of standing album sleeves (side spine text visible, perspective tilt, blurred edges) with an Albums/Playlists segmented toggle at top center, search button top right, a menu button top left, and a bottom mini player (art, title/artist, play button, queue button). Now-playing screen: sleeve on left, record sliding out of it, tonearm on a pivot base top right, background gradient taken from album art colors. Recreate the look only; do not copy text or assets from the app.

**Files:**
- Create: `Venus/Library/LibraryItem.swift`, `LibrarySource.swift`, `LibraryCarouselView.swift`, `SearchView.swift`, `MiniPlayerBar.swift`, `VenusTests/LibrarySourceTests.swift`; Modify: `RootView.swift`

**Interfaces:**
- Consumes: `PlayerHostView`, `MusicBridge`.
- Produces: `struct LibraryItem: Identifiable, Equatable { id: String; title: String; subtitle: String; artworkURL: URL?; kind: Kind }` with `enum Kind { case album, playlist }`; `enum LibrarySource { static func parse(_ json: [String: Any], kind: LibraryItem.Kind) -> [LibraryItem] }`; `MusicBridge.loadLibrary(kind:) async -> [LibraryItem]`, `MusicBridge.play(_ item: LibraryItem)`, `MusicBridge.search(_ query: String) async -> [LibraryItem]`.

- [ ] **Step 1:** Using REA on music.youtube.com (Task 2 notes), record how the library page exposes the user's albums and playlists (data source and selectors) and how to start one and run a search. Save fixtures.
- [ ] **Step 2:** Tests: `testParsesPlaylists`, `testParsesAlbums`, `testItemWithoutArtworkKept`, `testMalformedEntriesSkipped`, `testEmptyLibraryReturnsEmptyArray`. Run — FAIL; implement `LibrarySource.parse`; run — PASS.
- [ ] **Step 3:** Build `LibraryCarouselView` (horizontal scroll, `rotation3DEffect` per item by distance from center, spine title, blur at edges), the Albums/Playlists toggle, `SearchView`, and `MiniPlayerBar`. Tapping a sleeve calls `play(_:)` and opens the turntable with the record sliding out of the sleeve.
- [ ] **Step 4:** Empty library shows "Nothing here yet"; `status == .signedOut` shows a "Sign in to YouTube Music" card that presents the web view sheet; `.unreadable` shows "Can't read the player" with Retry.
- [ ] **Step 5:** Manual check of carousel, search, sign-in and error states against the screenshots. Commit.

### Task 7: Themes and vinyl textures

**Files:**
- Create: `Venus/Theme/VinylTheme.swift`, `ThemeStore.swift`, `ThemePickerView.swift`, `VenusTests/ThemeStoreTests.swift`

**Interfaces:**
- Produces: `struct VinylTheme: Codable, Equatable { background: ColorValue; accent: ColorValue; texture: VinylTexture }`; `enum VinylTexture: String, Codable { case solid, split, yolk, random }`; `final class ThemeStore: ObservableObject { @Published var theme: VinylTheme; func save(); static func load() -> VinylTheme }`.

- [ ] **Step 1:** Tests: `testRoundTripPersistsTheme`, `testCorruptDataFallsBackToDefault`, `testRandomTextureResolvesToConcreteTexture`.
- [ ] **Step 2:** FAIL, implement (UserDefaults JSON), PASS. Add picker with `ColorPicker`. Apply theme in `RecordView`. Commit.

### Task 8: Widgets (spike first)

**Files:**
- Create: `VenusWidget/NowSpinningWidget.swift`, `Shared/SnapshotStore.swift`, `VenusTests/SnapshotStoreTests.swift`

**Interfaces:**
- Produces: `struct WidgetSnapshot: Codable { title, artist: String; artworkData: Data?; theme: VinylTheme; isPlaying: Bool }`; `enum SnapshotStore { static func write(_: WidgetSnapshot); static func read() -> WidgetSnapshot? }`.

- [ ] **Step 1 (spike):** Try an App Group with the free Apple ID on the real iPad. If signing refuses the capability, record it and use the fallback: widgets render the placeholder with the saved default theme only, and the owner is told this limit.
- [ ] **Step 2:** Tests: `testWriteThenReadRoundTrips`, `testReadWithNoDataReturnsNil`, `testOversizedArtworkIsDownscaled`.
- [ ] **Step 3:** FAIL, implement, PASS. Build medium/large/"Now Spinning" widgets from the snapshot (record shown tilted with art; no continuous animation); placeholder when `read()` is nil; app calls `WidgetCenter.shared.reloadAllTimelines()` on track change. Commit.

### Task 9: Spinning-record clip export

**Files:**
- Create: `Venus/Share/ClipExporter.swift`, `VenusTests/ClipExporterTests.swift`

**Interfaces:**
- Produces: `enum ClipExporter { static func export(artwork: UIImage?, theme: VinylTheme, seconds: Double) async throws -> URL }`.

- [ ] **Step 1:** Tests: `testExportCreatesPlayableFile` (AVAsset duration ≈ requested ±0.2 s), `testNilArtworkStillExports`, `testZeroSecondsThrows`.
- [ ] **Step 2:** FAIL; implement with `ImageRenderer` frames at 30 fps into `AVAssetWriter` (H.264, 1080×1920); PASS.
- [ ] **Step 3:** Add Share button using `ShareLink`. Commit.

### Task 10: Share with friends

**Files:**
- Create: `README.md`

- [ ] **Step 1:** README covers: install Xcode, `brew install xcodegen`, `xcodegen`, set own bundle id and Apple ID, run on iPad, 7-day re-install, requires own YouTube Music Premium, unofficial/may break.
- [ ] **Step 2:** Push to a private GitHub repo (owner's choice) or zip it. Do not publish without owner approval.

---

## Self-review notes
- Spec coverage: turntable (5), YouTube Music playback (2–4), library/search/mini player (6), widgets (8), themes incl. splatter and marble textures and art-derived background (5,7), clips (9), friends (10), prerequisites and risks (1,2,8).
- Risks are front-loaded: Tasks 2 and 8 can stop or reshape the project.

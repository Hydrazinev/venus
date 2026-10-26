# Venus

A virtual record player for your iPad that plays **your own YouTube Music account**.

Pick a song and it appears as a spinning vinyl record with its album cover. The record, label and background change with every cover. Drop or lift the needle to play and pause, and swipe left or right to change songs.

> **Heads up:** this is a personal project, not a product. It is not on the App Store and never will be. It is not made by or connected to YouTube, Google or MD Vinyl (it is only inspired by MD Vinyl's look). It works by reading YouTube Music's own website inside the app, which is unofficial, so **it can stop working whenever YouTube changes their site.**

## What you need

- A **Mac** with the latest **Xcode** (free from the Mac App Store). Open Xcode once so it can finish installing.
- An **iPad** on iPadOS 17 or newer, and a USB cable.
- A free **Apple ID**. You do **not** need the paid developer program.
- Your own **YouTube Music** account. Premium is recommended (no ads, and background playback works best).
- [Homebrew](https://brew.sh), to install one small tool.

## Install it on your iPad

1. **Get the project** onto your Mac (the folder you were sent, or `git clone` it) and open Terminal in it.
2. **Install XcodeGen**, which builds the Xcode project for you:
   ```
   brew install xcodegen
   ```
3. **Make it yours.** Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` (it is never committed) and fill in two lines:
   - `DEVELOPMENT_TEAM` is **your** team ID. To find it, open Xcode, go to **Settings → Accounts**, sign in with your Apple ID and pick your Personal Team. The ID is the 10-character code shown for it, or in a project's **Signing & Capabilities**.
   - `PRODUCT_BUNDLE_IDENTIFIER` is a name nobody else uses, for example `com.yourname.venus`.
4. **Build the project:**
   ```
   xcodegen
   open Venus.xcodeproj
   ```
5. **Prepare the iPad.** Plug it in, unlock it and tap **Trust**. Then turn on **Settings → Privacy & Security → Developer Mode** (the iPad restarts).
6. **Run it.** In Xcode, pick your iPad from the device menu at the top and press **Run** (the triangle). The first build takes a few minutes.
7. **Trust yourself on the iPad:** **Settings → General → VPN & Device Management →** your Apple ID **→ Trust**. Then open Venus.

### The 7-day catch

Apps installed with a free Apple ID **stop opening after 7 days**, counted from when Apple creates the app's signing certificate (not from when you press Run). To renew it, plug the iPad in and press **Run** again in Xcode, or use `scripts/refresh-ipad.sh --force`, which makes sure Apple issues a fresh certificate. It takes about a minute, and your YouTube Music sign-in is kept as long as you don't delete the app.

### Refreshing without the cable (optional)

Plug the iPad in once, then in Xcode open **Window → Devices and Simulators**, select it and tick **Connect via network**. After that you can press Run over Wi-Fi.

To avoid even that, `scripts/refresh-ipad.sh --force` rebuilds and reinstalls Venus on your iPad in one command (cable or same Wi-Fi). `scripts/install-schedule.sh` makes your Mac check every hour and refresh once the certificate has 3 days or less left, as soon as your iPad is awake and on the same Wi-Fi, and warns you if it couldn't reach the iPad for several days. (A sleeping iPad can't be reached over Wi-Fi.) `scripts/uninstall-schedule.sh` turns that off. Your Mac has to be on, and on the same Wi-Fi as the iPad (some hotel and hotspot networks block that).

## Using it

- **First time:** open the library (it starts there). If asked, tap **⋯ → YouTube Music account…** and sign in to your own account, then tap **Done**.
- **For you:** your own YouTube Music recommendations. Tap a song to play it, or an album or playlist to see its songs and pick one.
- **Search:** the magnifying glass, then type and press Search.
- **Turntable:** tap the **tonearm** to play or pause. **Swipe left** for the next song and **right** for the previous. The stack button at the top-left goes back to the library.
- It keeps playing with the iPad locked.

## Privacy

- Venus talks only to **YouTube Music** (`music.youtube.com`) and Google's own picture servers for covers (`ytimg.com`, `googleusercontent.com` and similar, over HTTPS). There is **no analytics, no tracking, no ads and no third-party code**, and nothing is sent to the author.
- You sign in on **Google's own sign-in page**, shown inside the app. Venus never reads what you type there: its page scripts only run on `music.youtube.com`, and only read the song title, artist, cover and play position from the player bar. You can check this yourself in `Venus/Player/PlayerScript.swift`, and a test guards it.
- Your sign-in is kept in the app's private storage on **your** iPad, the same way a browser keeps it. The app also remembers your last recommendations (titles, artists and cover addresses), the last song you played and how far in you were, and downloaded covers there. Deleting the app removes all of it. You can also sign out of YouTube Music from its account menu.
- Because this is an unofficial app that you build yourself, **read the code before you type your Google password into it.** It is short, and it is yours.

## If something goes wrong

| What you see | What to try |
|---|---|
| The app won't open after about a week | Press Run in Xcode again (see "The 7-day catch"). |
| "Untrusted Developer" | Settings → General → VPN & Device Management → Trust. |
| Xcode says the bundle identifier is taken | Change `PRODUCT_BUNDLE_IDENTIFIER` in `Config/Local.xcconfig` to something more unique, run `xcodegen`, and try again. |
| A signing error mentioning your team | Check `DEVELOPMENT_TEAM` in `Config/Local.xcconfig`, and that you are signed in under Xcode → Settings → Accounts. |
| "For you" or search is empty or says it couldn't read the page | YouTube probably changed their site, or your sign-in expired. Try **⋯ → YouTube Music account…** to sign in again. |
| Songs don't play | Make sure you are signed in, and that YouTube Music works on that account in a normal browser. |

After changing `project.yml` or `Config/Local.xcconfig`, always run `xcodegen` again. The Xcode project is generated from it and is not saved in the repository.

## For developers

- SwiftUI, iPadOS 17+, generated with XcodeGen. Run the tests with `xcodebuild test -scheme Venus -destination 'platform=iOS Simulator,name=iPad Pro 11-inch (M5)'` (use any iPad simulator you have installed).
- Add `-demo` as a launch argument to skip YouTube Music and use a made-up song. `-demoCover dark|light|vivid` and `-demoPlaying YES` preview the record styles.
- The design, plan and notes on how YouTube Music's pages are read are in `docs/`.

## Please don't

Don't publish this app or its code under a name that suggests it comes from YouTube, Google or MD Vinyl. It is meant for your own use, with your own account.

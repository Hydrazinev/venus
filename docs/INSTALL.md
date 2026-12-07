# Installing Venus on your iPad

Back to the [README](../README.md).

## The quick way

Paste this into Terminal and follow what it says:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Hydrazinev/venus/main/scripts/bootstrap.sh)"
```

It installs what is missing (Xcode from the App Store, XcodeGen), sets up signing with your Apple ID, and installs Venus on your plugged-in iPad. The rest of this page is the same thing done by hand, if you prefer that or something goes wrong.

Optional settings for the command: `VENUS_INSTALL_DIR` (where to download, default `~/venus`), `VENUS_TEAM` (which team, if your Apple ID has several), `VENUS_BUNDLE_ID` (your own app id), `VENUS_DEVICE` (which iPad, by name, if several are plugged in).

## By hand

### What you need

- A **Mac** with the latest **Xcode** (free from the Mac App Store). Open Xcode once so it can finish installing.
- An **iPad** on iPadOS 17 or newer, and a USB cable.
- A free **Apple ID**. You do **not** need the paid developer program.
- Your own **YouTube Music** account. Premium is recommended (no ads, and background playback works best).
- [Homebrew](https://brew.sh), to install one small tool.

### Install it on your iPad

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

- **First time:** Venus shows its welcome screen. Tap **Sign in with Google** and sign in on Google's own pages (email, password, any verification). You land back on the turntable. Later, **⋯ → YouTube Music account…** opens YouTube Music itself, for example to switch accounts.
- **For you:** your own YouTube Music recommendations. Tap a song to play it, or an album or playlist to see its songs and pick one.
- **Search:** the magnifying glass, then type and press Search.
- **Turntable:** tap the **tonearm** to play or pause. **Swipe left** for the next song and **right** for the previous. The stack button at the top-left goes back to the library.
- It keeps playing with the iPad locked.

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


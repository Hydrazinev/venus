#!/bin/bash
# Sets Venus up for YOUR Apple ID and installs it on your iPad. Run by scripts/bootstrap.sh, or directly:
#   scripts/install.sh
# Safe to run again. Overrides: VENUS_TEAM (team ID), VENUS_BUNDLE_ID (app id), VENUS_DEVICE (iPad name or UDID).
set -euo pipefail
cd "$(dirname "$0")/.."

TOOLS="$HOME/Library/Application Support/Venus/tools"
export PATH="$TOOLS/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
say()  { printf '\n==> %s\n' "$*"; }
fail() { printf '\nProblem: %s\n' "$*" >&2; exit 1; }
ask()  { local a; read -r -p "$1 " a </dev/tty || true; printf '%s' "$a"; }

# 1. XcodeGen makes the Xcode project. Homebrew's copy if there is one, otherwise the official release.
if ! command -v xcodegen >/dev/null; then
  if command -v brew >/dev/null; then
    say 'Installing XcodeGen with Homebrew'
    brew install xcodegen >/dev/null || fail 'XcodeGen could not make the Xcode project (see the message above).'
  else
    say 'Downloading XcodeGen (the tool that makes the Xcode project)'
    tmp="$(mktemp -d)"
    curl -fsSL -o "$tmp/xcodegen.zip" https://github.com/yonaskolb/XcodeGen/releases/latest/download/xcodegen.zip
    unzip -q "$tmp/xcodegen.zip" -d "$tmp"
    mkdir -p "$TOOLS"
    rm -rf "$TOOLS/bin" "$TOOLS/share"
    cp -R "$tmp/xcodegen/bin" "$tmp/xcodegen/share" "$TOOLS/"      # xcodegen finds its presets in ../share
    rm -rf "$tmp"
  fi
fi

# 2. Your Apple ID's team, read from Xcode. Sign in once under Xcode > Settings > Accounts (free Apple ID is fine).
find_team() {
  defaults export com.apple.dt.Xcode - 2>/dev/null | python3 -c '
import plistlib, sys
try: teams = [t for v in plistlib.loads(sys.stdin.buffer.read()).get("IDEProvisioningTeamByIdentifier", {}).values() for t in v]
except Exception: teams = []
teams.sort(key=lambda t: not t.get("isFreeProvisioningTeam", False))   # a Personal Team first
if teams: print(teams[0].get("teamID", ""))
' || true
}
if [ -f Config/Local.xcconfig ]; then
  say 'Using your settings in Config/Local.xcconfig'
else
  TEAM="${VENUS_TEAM:-$(find_team)}"
  if [ -z "$TEAM" ]; then
    say 'Sign in to Xcode with your Apple ID (a free one is fine)'
    echo 'In Xcode: Settings (Command-,) > Accounts > + > Apple ID. This window carries on once you are signed in.'
    open -a Xcode || true
    for _ in $(seq 1 360); do sleep 5; TEAM="$(find_team)"; [ -n "$TEAM" ] && break; done
    [ -n "$TEAM" ] || fail 'No Apple ID found in Xcode. Sign in under Xcode > Settings > Accounts, then run this again.'
  fi
  # A unique app id per person: Apple refuses an id that someone else already registered.
  BUNDLE="${VENUS_BUNDLE_ID:-com.venus.player.$(printf '%s' "$TEAM" | tr 'A-Z' 'a-z')}"
  printf '// Your own settings, made by scripts/install.sh. Never committed.\nPRODUCT_BUNDLE_IDENTIFIER = %s\nDEVELOPMENT_TEAM = %s\n' "$BUNDLE" "$TEAM" > Config/Local.xcconfig
  say "Signing with your team $TEAM as $BUNDLE"
fi
xcodegen >/dev/null || fail 'XcodeGen could not make the Xcode project (see the message above).'

# 3. The iPad: plugged in, trusted, Developer Mode on.
JSON="$(mktemp)"; trap 'rm -f "$JSON"' EXIT
ipad_state() {
  xcrun devicectl list devices --json-output "$JSON" >/dev/null 2>&1 || true
  VENUS_DEVICE="${VENUS_DEVICE:-}" python3 - "$JSON" <<'PY'
import json, os, sys
want = os.environ.get("VENUS_DEVICE", "")
try: devices = json.load(open(sys.argv[1]))["result"]["devices"]
except Exception: devices = []
best, sleeping = "none", ""
for d in devices:
    hw, cp, dp = d.get("hardwareProperties", {}), d.get("connectionProperties", {}), d.get("deviceProperties", {})
    if hw.get("reality") != "physical" or "iPad" not in hw.get("productType", ""): continue
    if want and want not in (dp.get("name"), hw.get("udid")): continue
    if cp.get("pairingState") != "paired": best = "unpaired"; continue
    if cp.get("tunnelState") != "connected":
        if best == "none": best, sleeping = "asleep", hw["udid"]
        continue
    if dp.get("developerModeStatus") != "enabled": print("devmode " + hw["udid"]); sys.exit()
    print("ready " + hw["udid"]); sys.exit()
print((best + " " + sleeping).strip())
PY
}
say 'Connecting to your iPad'
last=''
for _ in $(seq 1 240); do
  state="$(ipad_state)"
  case "$state" in
    ready*) break ;;
    asleep*) xcrun devicectl device info details --device "${state#asleep }" --timeout 8 >/dev/null 2>&1 || true   # wakes the connection
             state="$(ipad_state)"; case "$state" in ready*) break ;; esac ;;
  esac
  if [ "${state%% *}" != "$last" ]; then
    case "${state%% *}" in
      none)     echo 'Plug your iPad into this Mac with a cable and unlock it.' ;;
      unpaired) echo 'On the iPad, tap "Trust" and enter its passcode.' ;;
      asleep)   echo 'Unlock your iPad and keep it awake.' ;;
      devmode)  echo 'Turn on Developer Mode on the iPad: Settings > Privacy & Security > Developer Mode (near the bottom).'
                echo 'The iPad restarts; after it does, unlock it and tap "Turn On".'
                echo "(If you can't find the switch, open Xcode once with the iPad plugged in, then look again.)" ;;
    esac
    last="${state%% *}"
  fi
  sleep 5
done
case "$state" in ready*) DEVICE="${state#ready }" ;; *) fail 'The iPad is not ready yet. Fix the step above, then run this again.' ;; esac

# 4. Build, sign with a fresh 7-day certificate, install. (The same script keeps it working later.)
say 'Building Venus and installing it on your iPad (the first build takes a few minutes)'
if ! VENUS_DEVICE="$DEVICE" /bin/bash scripts/refresh-ipad.sh --force; then
  echo
  echo 'The build or install failed. Details: ~/Library/Application Support/Venus/build.log (and install.log)'
  echo 'Common causes: not signed in to Xcode; a free Apple ID can only have 3 sideloaded apps at a time'
  echo '(delete one from the iPad); or the iPad locked during the install. Then run this again.'
  exit 1
fi

# 5. Trust the developer (once) and open it.
BUNDLE_ID="$(sed -n 's/^ *PRODUCT_BUNDLE_IDENTIFIER *= *//p' Config/Local.xcconfig | tail -1)"
for attempt in 1 2 3; do
  if xcrun devicectl device process launch --device "$DEVICE" "$BUNDLE_ID" >/dev/null 2>&1; then
    say 'Venus is open on your iPad. Sign in to YouTube Music in it and pick a song.'
    break
  fi
  if [ "$attempt" = 3 ]; then echo 'Open Venus from the iPad home screen once you have trusted it.'; break; fi
  say 'One last step on the iPad: Settings > General > VPN & Device Management > your Apple ID > Trust'
  ask 'Press Return when done.' >/dev/null
done

# 6. Free signing lasts 7 days. Offer to keep it fresh automatically.
echo
echo 'Apps signed with a free Apple ID stop opening after 7 days.'
if [ -f "$HOME/Library/LaunchAgents/com.venus.refresh.plist" ]; then
  echo 'Automatic refresh is already on.'
else
  case "$(ask 'Let this Mac refresh Venus automatically when the iPad is nearby? [Y/n]')" in
    n|N|no|No) echo "OK. To refresh by hand later: $(pwd)/scripts/refresh-ipad.sh --force" ;;
    *) /bin/bash scripts/install-schedule.sh
       echo 'Tip: for refreshes over Wi-Fi, open Xcode > Window > Devices and Simulators, select the iPad and tick "Connect via network".' ;;
  esac
fi
say 'Done. Enjoy your records.'

#!/bin/bash
# Rebuilds Venus and reinstalls it on your iPad, so the free signing never runs out.
# Works over the cable or over Wi-Fi (the iPad must be paired once, on the same network, and AWAKE and unlocked:
# a sleeping iPad cannot be reached over Wi-Fi).
#
#   scripts/refresh-ipad.sh            refresh only if the signing certificate has 3 days or less left
#   scripts/refresh-ipad.sh --force    refresh now
#
# Pick a specific iPad with VENUS_DEVICE="<name or UDID>"; otherwise the first real, reachable iPad is used.
#
# How the free signing works: Apple issues a certificate ("provisioning profile") that lasts 7 DAYS FROM THE DAY
# IT IS CREATED. Reinstalling the app with an old certificate does NOT extend that, and Xcode quietly reuses an old
# one while it is still valid. So each refresh first removes the cached certificates for this app, which makes
# Xcode ask Apple for a brand new one, and then records the real expiry date from the build.

export PATH="$HOME/Library/Application Support/Venus/tools/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"   # tools/bin: XcodeGen when install.sh downloaded it
cd "$(dirname "$0")/.." || exit 1

STATE="$HOME/Library/Application Support/Venus"
EXPIRES="$STATE/profile-expires"          # epoch seconds when the installed app's certificate runs out
NOTIFIED="$STATE/last-notified"
LOCK="$STATE/refresh.lock"
REFRESH_WHEN_LEFT=$((3 * 86400))          # refresh once this little time is left
WARN_WHEN_LEFT=$((2 * 86400))             # nudge you if the iPad cannot be reached and this little is left
FORCE=0; [ "${1:-}" = "--force" ] && FORCE=1
mkdir -p "$STATE"

log()    { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }
notify() { osascript -e "display notification \"$2\" with title \"$1\"" >/dev/null 2>&1; }
secs_left() { [ -f "$EXPIRES" ] && echo $(( $(cat "$EXPIRES") - $(date +%s) )) || echo -1; }   # -1 = unknown or already expired
describe()  { local s; s=$(secs_left); if [ ! -f "$EXPIRES" ]; then echo "expiry unknown"; elif [ "$s" -le 0 ]; then echo "EXPIRED"; else echo "$((s / 86400)) day(s) $((s % 86400 / 3600)) h left"; fi; }

# One run at a time.
if ! mkdir "$LOCK" 2>/dev/null; then log "another refresh is running; stopping"; exit 0; fi
trap 'rmdir "$LOCK"' EXIT

LEFT=$(secs_left)
if [ "$FORCE" = 0 ] && [ -f "$EXPIRES" ] && [ "$LEFT" -gt "$REFRESH_WHEN_LEFT" ]; then log "signing: $(describe); nothing to do"; exit 0; fi

# Find a real iPad that is reachable right now (cable or Wi-Fi). An iPad that has gone to sleep often shows as
# "disconnected" until something knocks on its door, so ask it for its details (which opens the connection) and look
# again, a few times, before giving up.
JSON="$STATE/devices.json"
find_device() {
  xcrun devicectl list devices --json-output "$JSON" >/dev/null 2>&1
  VENUS_DEVICE="${VENUS_DEVICE:-}" python3 - "$JSON" "$1" <<'PY'
import json, os, sys
want, mode = os.environ.get("VENUS_DEVICE", ""), sys.argv[2]        # mode: "connected" or "any"
try: devices = json.load(open(sys.argv[1]))["result"]["devices"]
except Exception: sys.exit(0)
for d in devices:
    hw, cp, dp = d.get("hardwareProperties", {}), d.get("connectionProperties", {}), d.get("deviceProperties", {})
    if hw.get("reality") != "physical" or "iPad" not in hw.get("productType", ""): continue
    if want and want not in (dp.get("name"), hw.get("udid")): continue
    if mode == "connected" and cp.get("tunnelState") != "connected": continue
    print(hw["udid"]); break
PY
}
DEVICE=$(find_device connected)
for attempt in 1 2 3 4; do
  [ -n "$DEVICE" ] && break
  KNOWN=$(find_device any)
  [ -z "$KNOWN" ] && break                                          # no paired iPad at all
  xcrun devicectl device info details --device "$KNOWN" --timeout 8 >/dev/null 2>&1
  sleep 2
  DEVICE=$(find_device connected)
done

if [ -z "$DEVICE" ]; then
  log "no iPad reachable (same Wi-Fi? awake and unlocked? paired?). Signing: $(describe)"
  # The hourly schedule keeps retrying silently; nudge at most once every 20 hours.
  if [ ! -f "$EXPIRES" ] || [ "$LEFT" -le "$WARN_WHEN_LEFT" ]; then
    LAST=$( [ -f "$NOTIFIED" ] && cat "$NOTIFIED" || echo 0 )
    if [ $(( $(date +%s) - LAST )) -ge 72000 ]; then
      if [ -f "$EXPIRES" ] && [ "$LEFT" -le 0 ]; then MSG="Venus has stopped working. Plug in your iPad, or wake it on the same Wi-Fi as this Mac."
      else MSG="Venus needs a refresh soon. Wake your iPad on the same Wi-Fi as this Mac, or plug it in."; fi
      notify "Venus needs a refresh" "$MSG"
      date +%s > "$NOTIFIED"
    fi
  fi
  exit 0
fi

# Remove this app's cached certificates so Xcode requests a fresh one. They are kept aside and put back if the build fails.
BACKUP="$STATE/profile-backup"; rm -rf "$BACKUP"; mkdir -p "$BACKUP"
REMOVED=$(python3 - "$BACKUP" <<'PY'
import os, plistlib, re, shutil, subprocess, sys
backup = sys.argv[1]
# The app's name: Config/Local.xcconfig (your own) overrides Config/Venus.xcconfig (the shared default).
bundle = None
for f in ("Config/Venus.xcconfig", "Config/Local.xcconfig"):
    try:
        for line in open(f):
            m = re.match(r"\s*PRODUCT_BUNDLE_IDENTIFIER\s*=\s*(\S+)", line)
            if m: bundle = m.group(1)
    except OSError: pass
removed = 0
folder = os.path.expanduser("~/Library/Developer/Xcode/UserData/Provisioning Profiles")
if bundle and os.path.isdir(folder):
    for name in os.listdir(folder):
        if not name.endswith(".mobileprovision"): continue
        path = os.path.join(folder, name)
        raw = subprocess.run(["security", "cms", "-D", "-i", path], capture_output=True).stdout
        try: info = plistlib.loads(raw)
        except Exception: continue
        if info.get("Entitlements", {}).get("application-identifier", "").endswith("." + bundle):
            shutil.move(path, os.path.join(backup, name)); removed += 1
print(removed)
PY
)
restore_profiles() {
  local dir="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
  [ -n "$(ls -A "$BACKUP" 2>/dev/null)" ] && mkdir -p "$dir" && mv "$BACKUP"/* "$dir"/ 2>/dev/null
}

log "found iPad $DEVICE; building with a fresh certificate (signing was: $(describe); set aside $REMOVED cached certificate(s))"
command -v xcodegen >/dev/null && xcodegen >/dev/null 2>&1
BUILD="$STATE/build"
# Start from nothing: an up-to-date old build would be reused as is, with its old certificate still inside.
rm -rf "$BUILD"
if ! xcodebuild build -scheme Venus -configuration Release -destination "id=$DEVICE" \
      -allowProvisioningUpdates -derivedDataPath "$BUILD" >"$STATE/build.log" 2>&1; then
  restore_profiles
  log "build failed (the old certificates were put back); see $STATE/build.log"
  notify "Venus refresh failed" "The build failed. Open the project in Xcode and press Run."
  exit 1
fi

APP="$BUILD/Build/Products/Release-iphoneos/Venus.app"
# What the new build is really good until.
NEW_EXPIRY=$(security cms -D -i "$APP/embedded.mobileprovision" 2>/dev/null | plutil -extract ExpirationDate raw -o - - 2>/dev/null)
NEW_EPOCH=$( [ -n "$NEW_EXPIRY" ] && date -j -u -f "%Y-%m-%dT%H:%M:%SZ" "$NEW_EXPIRY" +%s 2>/dev/null )
if [ -z "$NEW_EPOCH" ]; then log "could not read the new certificate's expiry date"; fi

log "installing"
if ! xcrun devicectl device install app --device "$DEVICE" "$APP" >"$STATE/install.log" 2>&1; then
  restore_profiles
  log "install failed; see $STATE/install.log"
  notify "Venus refresh failed" "Couldn't install on the iPad. Make sure it is unlocked and on the same Wi-Fi."
  exit 1
fi

rm -rf "$BACKUP"
[ -n "$NEW_EPOCH" ] && echo "$NEW_EPOCH" > "$EXPIRES"
log "done: Venus refreshed on the iPad. Signing now: $(describe)"
if [ -n "$NEW_EPOCH" ] && [ $(( NEW_EPOCH - $(date +%s) )) -lt $((5 * 86400)) ]; then
  log "WARNING: the new certificate is not fresh (expires in under 5 days)"
  notify "Venus: certificate not renewed" "Apple gave an older certificate. Run the refresh again."
fi
notify "Venus refreshed" "Signed until $(date -r "${NEW_EPOCH:-0}" '+%b %d')."

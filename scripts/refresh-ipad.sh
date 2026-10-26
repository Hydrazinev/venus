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

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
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

# Find a real iPad that is reachable right now (cable or Wi-Fi).
JSON="$STATE/devices.json"
xcrun devicectl list devices --json-output "$JSON" >/dev/null 2>&1
DEVICE=$(VENUS_DEVICE="${VENUS_DEVICE:-}" python3 - "$JSON" <<'PY'
import json, os, sys
want = os.environ.get("VENUS_DEVICE", "")
try: devices = json.load(open(sys.argv[1]))["result"]["devices"]
except Exception: sys.exit(0)
for d in devices:
    hw, cp, dp = d.get("hardwareProperties", {}), d.get("connectionProperties", {}), d.get("deviceProperties", {})
    if hw.get("reality") != "physical" or "iPad" not in hw.get("productType", ""): continue
    if cp.get("tunnelState") != "connected": continue
    if want and want not in (dp.get("name"), hw.get("udid")): continue
    print(hw["udid"]); break
PY
)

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
BUNDLE_ID=$(grep -h "^PRODUCT_BUNDLE_IDENTIFIER" Config/Local.xcconfig Config/Venus.xcconfig 2>/dev/null | tail -1 | sed 's/.*= *//')
BACKUP="$STATE/profile-backup"; rm -rf "$BACKUP"; mkdir -p "$BACKUP"
for dir in "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles" "$HOME/Library/MobileDevice/Provisioning Profiles"; do
  [ -d "$dir" ] || continue
  while IFS= read -r -d '' f; do
    if [ -n "$BUNDLE_ID" ] && security cms -D -i "$f" 2>/dev/null | grep -q "$BUNDLE_ID"; then
      mkdir -p "$BACKUP/$(basename "$dir")"; mv "$f" "$BACKUP/$(basename "$dir")/"
    fi
  done < <(find "$dir" -name '*.mobileprovision' -print0 2>/dev/null)
done
restore_profiles() {
  for dir in "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles" "$HOME/Library/MobileDevice/Provisioning Profiles"; do
    [ -d "$BACKUP/$(basename "$dir")" ] && mkdir -p "$dir" && mv "$BACKUP/$(basename "$dir")"/* "$dir"/ 2>/dev/null
  done
}

log "found iPad $DEVICE; building with a fresh certificate (signing was: $(describe))"
command -v xcodegen >/dev/null && xcodegen >/dev/null 2>&1
BUILD="$STATE/build"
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

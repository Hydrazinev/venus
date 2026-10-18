#!/bin/bash
# Rebuilds Venus and reinstalls it on your iPad, so the free 7-day signing never runs out.
# Works over the cable or over Wi-Fi (the iPad must be paired once, on the same network, and AWAKE and unlocked:
# a sleeping iPad cannot be reached over Wi-Fi).
#
#   scripts/refresh-ipad.sh            refresh only if the last refresh is older than 4 days
#   scripts/refresh-ipad.sh --force    refresh now
#
# Pick a specific iPad with VENUS_DEVICE="<name or UDID>"; otherwise the first real, reachable iPad is used.

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
cd "$(dirname "$0")/.." || exit 1

STATE="$HOME/Library/Application Support/Venus"
STAMP="$STATE/last-refresh"
NOTIFIED="$STATE/last-notified"
LOCK="$STATE/refresh.lock"
MIN_DAYS=4          # skip if refreshed more recently than this
WARN_DAYS=5         # nudge you if it has been this long (the app expires at 7)
FORCE=0; [ "${1:-}" = "--force" ] && FORCE=1
mkdir -p "$STATE"

log()    { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }
notify() { osascript -e "display notification \"$2\" with title \"$1\"" >/dev/null 2>&1; }
age_days() { [ -f "$STAMP" ] && echo $(( ( $(date +%s) - $(cat "$STAMP") ) / 86400 )) || echo 999; }

# One run at a time.
if ! mkdir "$LOCK" 2>/dev/null; then log "another refresh is running; stopping"; exit 0; fi
trap 'rmdir "$LOCK"' EXIT

AGE=$(age_days)
if [ "$FORCE" = 0 ] && [ "$AGE" -lt "$MIN_DAYS" ]; then log "refreshed $AGE day(s) ago; nothing to do"; exit 0; fi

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
  log "no iPad reachable (is it on the same Wi-Fi, unlocked, and paired?). Last refresh: $AGE day(s) ago"
  # The hourly schedule keeps retrying silently; nudge at most once every 20 hours.
  if [ "$AGE" -ge "$WARN_DAYS" ]; then
    LAST=$( [ -f "$NOTIFIED" ] && cat "$NOTIFIED" || echo 0 )
    if [ $(( $(date +%s) - LAST )) -ge 72000 ]; then
      notify "Venus needs a refresh" "Wake your iPad on the same Wi-Fi as this Mac (or plug it in). It expires after 7 days."
      date +%s > "$NOTIFIED"
    fi
  fi
  exit 0
fi

log "found iPad $DEVICE; building"
command -v xcodegen >/dev/null && xcodegen >/dev/null 2>&1
BUILD="$STATE/build"
if ! xcodebuild build -scheme Venus -configuration Release -destination "id=$DEVICE" \
      -allowProvisioningUpdates -derivedDataPath "$BUILD" >"$STATE/build.log" 2>&1; then
  log "build failed; see $STATE/build.log"
  notify "Venus refresh failed" "The build failed. Open the project in Xcode and press Run."
  exit 1
fi

APP="$BUILD/Build/Products/Release-iphoneos/Venus.app"
log "installing"
if ! xcrun devicectl device install app --device "$DEVICE" "$APP" >"$STATE/install.log" 2>&1; then
  log "install failed; see $STATE/install.log"
  notify "Venus refresh failed" "Couldn't install on the iPad. Make sure it is unlocked and on the same Wi-Fi."
  exit 1
fi

date +%s > "$STAMP"
log "done: Venus refreshed on the iPad"
notify "Venus refreshed" "Good for another 7 days."

#!/bin/bash
# Makes your Mac run scripts/refresh-ipad.sh every hour (and when you log in).
# The script skips the work unless the last refresh is 4+ days old, so almost every run does nothing.
# Hourly matters: a sleeping iPad cannot be reached, so the refresh happens at the first hour
# when the iPad happens to be awake and on the same Wi-Fi as the Mac.
set -e
cd "$(dirname "$0")/.."
SCRIPT="$(pwd)/scripts/refresh-ipad.sh"
PLIST="$HOME/Library/LaunchAgents/com.venus.refresh.plist"
LOG="$HOME/Library/Logs/venus-refresh.log"
mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"

cat > "$PLIST" <<PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>com.venus.refresh</string>
  <key>ProgramArguments</key>
  <array><string>/bin/bash</string><string>$SCRIPT</string></array>
  <key>StartInterval</key><integer>3600</integer>
  <key>RunAtLoad</key><true/>
  <key>StandardOutPath</key><string>$LOG</string>
  <key>StandardErrorPath</key><string>$LOG</string>
</dict>
</plist>
PLISTEOF

plutil -lint "$PLIST" >/dev/null
launchctl bootout "gui/$(id -u)" "$PLIST" 2>/dev/null || true     # replace an older copy if there is one
launchctl bootstrap "gui/$(id -u)" "$PLIST"
echo "Installed. Venus will be refreshed automatically. Log: $LOG"
echo "Turn it off any time with: scripts/uninstall-schedule.sh"

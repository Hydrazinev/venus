#!/bin/bash
# Stops the automatic refresh and removes it from your Mac.
PLIST="$HOME/Library/LaunchAgents/com.venus.refresh.plist"
launchctl bootout "gui/$(id -u)" "$PLIST" 2>/dev/null
rm -f "$PLIST"
echo "Automatic refresh removed."

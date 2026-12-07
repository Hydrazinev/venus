#!/bin/bash
# One-command install of Venus. Paste into Terminal:
#
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Hydrazinev/venus/main/scripts/bootstrap.sh)"
#
# Checks for Xcode (and waits while you install it), downloads the project to ~/venus (or VENUS_INSTALL_DIR),
# then runs scripts/install.sh from it. Safe to run again: it reuses the download and never deletes your files.
# Uses the Bash 3.2 that comes with macOS.
set -euo pipefail

VENUS_REPO_URL='https://github.com/Hydrazinev/venus.git'

say()  { printf '\n==> %s\n' "$*"; }
fail() { printf '\nProblem: %s\n' "$*" >&2; exit 1; }

[ "$(uname)" = Darwin ] || fail 'Venus is installed from a Mac.'

find_xcode() {
  local c app
  for c in "${DEVELOPER_DIR:-}" "$(xcode-select -p 2>/dev/null || true)" \
      /Applications/Xcode.app/Contents/Developer "$HOME/Applications/Xcode.app/Contents/Developer"; do
    [ -n "$c" ] && [ -x "$c/usr/bin/xcodebuild" ] && [ -d "$c/Platforms/iPhoneOS.platform" ] && { printf '%s\n' "$c"; return 0; }
  done
  while IFS= read -r app; do
    [ -x "$app/Contents/Developer/usr/bin/xcodebuild" ] && { printf '%s/Contents/Developer\n' "$app"; return 0; }
  done < <(mdfind 'kMDItemCFBundleIdentifier == "com.apple.dt.Xcode"' 2>/dev/null || true)
  return 1
}

# Wait (up to 2 hours) for a full, set-up Xcode. Command Line Tools alone cannot build iPad apps.
store_opened=0; app_opened=''; waited=0
while true; do
  if dir="$(find_xcode)"; then
    if DEVELOPER_DIR="$dir" "$dir/usr/bin/xcodebuild" -checkFirstLaunchStatus >/dev/null 2>&1; then
      export DEVELOPER_DIR="$dir"      # for this install only; the Mac's own setting is left alone
      say 'Xcode is ready.'
      break
    fi
    if [ "$app_opened" != "$dir" ]; then
      say 'Finish setting up Xcode: open it, accept the license and let it install its components (include iOS).'
      open "${dir%/Contents/Developer}" || true; app_opened="$dir"
    fi
  elif [ "$store_opened" = 0 ]; then
    say 'Venus is built with Xcode (free). Opening its Mac App Store page.'
    echo 'Click Get / Install. When it finishes, open Xcode once. This window carries on by itself.'
    echo 'Xcode is a large download. You can press Control-C and paste the same command later.'
    open 'macappstore://apps.apple.com/app/id497799835' || true
    store_opened=1
  fi
  [ "$waited" -ge 7200 ] && fail 'Xcode is not ready yet. Finish installing it, then paste the same command again.'
  sleep 5; waited=$((waited + 5))
  [ $((waited % 60)) = 0 ] && echo 'Still waiting for Xcode...'
done

TARGET="${VENUS_INSTALL_DIR:-$HOME/venus}"
if [ -e "$TARGET" ]; then
  remote="$(git -C "$TARGET" config --get remote.origin.url 2>/dev/null || true)"
  case "$remote" in
    "$VENUS_REPO_URL"|https://github.com/Hydrazinev/venus|git@github.com:Hydrazinev/venus.git) ;;
    *) fail "$TARGET already exists and is not a Venus download. It was left alone. Set VENUS_INSTALL_DIR to another folder." ;;
  esac
  say "Using the existing download in $TARGET"
  if [ "$(git -C "$TARGET" symbolic-ref --short HEAD 2>/dev/null)" = main ] && [ -z "$(git -C "$TARGET" status --porcelain)" ]; then
    git -C "$TARGET" pull --ff-only --quiet origin main || echo '(Could not update it; installing the copy you have.)'
  else
    echo '(It has local changes, so it was not updated.)'
  fi
else
  say "Downloading Venus to $TARGET"
  git clone --quiet "$VENUS_REPO_URL" "$TARGET"
fi

exec /bin/bash "$TARGET/scripts/install.sh"

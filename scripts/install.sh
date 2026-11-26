#!/usr/bin/env bash
# Build a signed Release build and install it to ~/Applications (override with
# INSTALL_DIR, e.g. INSTALL_DIR=/Applications from an admin account).
# Signed with your Personal Team dev cert — runs locally with no Gatekeeper
# warning (locally built, not quarantined) and supports launch-at-login.
set -euo pipefail

cd "$(dirname "$0")/.."

echo "==> Generating project"
xcodegen generate

echo "==> Building Release"
xcodebuild -project WalkingPadTracker.xcodeproj -scheme WalkingPadTracker \
  -configuration Release -derivedDataPath build/release build

APP="build/release/Build/Products/Release/WalkingPad Tracker.app"
INSTALL_DIR="${INSTALL_DIR:-$HOME/Applications}"
DEST="$INSTALL_DIR/WalkingPad Tracker.app"

echo "==> Installing to $DEST"
# Quit any running instance so the bundle can be replaced cleanly.
osascript -e 'quit app "WalkingPad Tracker"' 2>/dev/null || true
osascript -e 'quit app "WalkingPadTracker"' 2>/dev/null || true
sleep 1
mkdir -p "$INSTALL_DIR"
rm -rf "$DEST" "$INSTALL_DIR/WalkingPadTracker.app"  # remove old unspaced bundle too
ditto "$APP" "$DEST"

echo "==> Launching"
open "$DEST"
echo "Done. WalkingPad Tracker is in your menu bar."

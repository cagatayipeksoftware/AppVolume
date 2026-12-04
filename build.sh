#!/bin/bash
# Build AppVolume.app, install it to ~/Applications and launch it.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release
APP=build/AppVolume.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/AppVolume "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"
codesign --force --sign - --entitlements Resources/AppVolume.entitlements "$APP"

DEST="$HOME/Applications/AppVolume.app"
pkill -x AppVolume 2>/dev/null && sleep 1 || true
mkdir -p "$HOME/Applications"
rm -rf "$DEST"
cp -R "$APP" "$DEST"
open "$DEST"
echo "Kuruldu: $DEST"

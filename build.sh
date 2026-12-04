#!/bin/bash
# Build AppVolume.app, install it to ~/Applications and launch it.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release
APP=build/AppVolume.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/AppVolume "$APP/Contents/MacOS/"
sed -e 's/$(PRODUCT_BUNDLE_IDENTIFIER)/com.cagatayipeksoftware.AppVolume/' \
    -e 's/$(EXECUTABLE_NAME)/AppVolume/' -e 's/$(MARKETING_VERSION)/1.0/' \
    -e 's/$(CURRENT_PROJECT_VERSION)/1/' -e 's/$(MACOSX_DEPLOYMENT_TARGET)/15.0/' \
    Resources/Info.plist > "$APP/Contents/Info.plist"
cp -R Resources/Localization/*.lproj "$APP/Contents/Resources/"
xcrun actool Resources/Assets.xcassets --compile "$APP/Contents/Resources" --platform macosx \
    --minimum-deployment-target 15.0 --app-icon AppIcon --output-partial-info-plist /dev/null >/dev/null
xattr -cr "$APP"
codesign --force --sign - --entitlements Resources/AppVolume.entitlements "$APP"

DEST="$HOME/Applications/AppVolume.app"
pkill -x AppVolume 2>/dev/null && sleep 1 || true
mkdir -p "$HOME/Applications"
rm -rf "$DEST"
cp -R "$APP" "$DEST"
open "$DEST"
echo "Kuruldu: $DEST"

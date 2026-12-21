#!/bin/bash
# Build build/Shotpin.app with SwiftPM (works with Command Line Tools only).
# Usage: scripts/build-app.sh [debug|release] [--universal]
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-debug}"
UNIVERSAL="${2:-}"
BUNDLE_ID="io.github.hongspell.shotpin"
VERSION="$(sed -n 's/.*MARKETING_VERSION: "\(.*\)"/\1/p' project.yml)"
BUILD="$(sed -n 's/.*CURRENT_PROJECT_VERSION: "\(.*\)"/\1/p' project.yml)"
APP="build/Shotpin.app"

# Signing identity: Local.xcconfig overrides the ad-hoc default.
IDENTITY="-"
if [ -f Local.xcconfig ]; then
  VALUE="$(sed -n 's/^CODE_SIGN_IDENTITY *= *//p' Local.xcconfig | tail -1)"
  if [ -n "$VALUE" ]; then IDENTITY="$VALUE"; fi
fi

if [ "$UNIVERSAL" = "--universal" ]; then
  swift build -c "$CONFIG" --triple arm64-apple-macosx14.0
  swift build -c "$CONFIG" --triple x86_64-apple-macosx14.0
  ARM="$(swift build -c "$CONFIG" --triple arm64-apple-macosx14.0 --show-bin-path)"
  X86="$(swift build -c "$CONFIG" --triple x86_64-apple-macosx14.0 --show-bin-path)"
  BIN="$ARM"
else
  swift build -c "$CONFIG"
  BIN="$(swift build -c "$CONFIG" --show-bin-path)"
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
if [ "$UNIVERSAL" = "--universal" ]; then
  lipo -create "$ARM/Shotpin" "$X86/Shotpin" -output "$APP/Contents/MacOS/Shotpin"
else
  cp "$BIN/Shotpin" "$APP/Contents/MacOS/Shotpin"
fi

sed -e "s/\$(EXECUTABLE_NAME)/Shotpin/" \
    -e "s/\$(PRODUCT_BUNDLE_IDENTIFIER)/$BUNDLE_ID/" \
    -e "s/\$(PRODUCT_NAME)/Shotpin/" \
    -e "s/\$(MARKETING_VERSION)/$VERSION/" \
    -e "s/\$(CURRENT_PROJECT_VERSION)/$BUILD/" \
    -e "s/\$(MACOSX_DEPLOYMENT_TARGET)/14.0/" \
    Shotpin/Resources/Info.plist > "$APP/Contents/Info.plist"

python3 scripts/xcstrings_to_strings.py Shotpin/Resources/Localizable.xcstrings "$APP/Contents/Resources"
if [ -f Shotpin/Resources/AppIcon.icns ]; then
  cp Shotpin/Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi
# Resource bundles of SwiftPM dependencies (KeyboardShortcuts localizations).
find "$BIN" -maxdepth 1 -name "*.bundle" -exec cp -R {} "$APP/Contents/Resources/" \;

codesign --force --options runtime \
  --entitlements Shotpin/Resources/Shotpin.entitlements \
  --sign "$IDENTITY" "$APP"
echo "Built $APP (signed with: $IDENTITY)"

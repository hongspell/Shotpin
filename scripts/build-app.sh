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

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

if [ "$UNIVERSAL" = "--universal" ]; then
  # Both triples build into the same products directory, so copy each slice out before the next.
  SLICES="build/slices"
  mkdir -p "$SLICES"
  for ARCH in arm64 x86_64; do
    swift build -c "$CONFIG" --triple "$ARCH-apple-macosx14.0"
    BIN="$(swift build -c "$CONFIG" --triple "$ARCH-apple-macosx14.0" --show-bin-path)"
    cp "$BIN/Shotpin" "$SLICES/Shotpin-$ARCH"
  done
  lipo -create "$SLICES/Shotpin-arm64" "$SLICES/Shotpin-x86_64" -output "$APP/Contents/MacOS/Shotpin"
  rm -rf "$SLICES"
else
  swift build -c "$CONFIG"
  BIN="$(swift build -c "$CONFIG" --show-bin-path)"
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

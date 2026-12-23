#!/bin/bash
# Regenerate every image used by the README and the user guide.
#   docs/images/           language-neutral scenes, rendered offscreen over a synthetic desktop
#   docs/images/zh-Hans/   scenes with Chinese UI text, plus real captures of Shotpin's own
#                          windows and menus (needs the debug app and Screen Recording access)
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
TMP="$ROOT/build/guide-images"
rm -rf "$TMP"
mkdir -p "$TMP" docs/images/zh-Hans

SHOTPIN_DEMO_DIR="$ROOT/docs/images" scripts/test.sh >/dev/null
SHOTPIN_DEMO_DIR="$TMP/zh" SHOTPIN_DEMO_LANG=zh-Hans scripts/test.sh >/dev/null
cp "$TMP/zh/record.png" "$TMP/zh/record-toolbar.png" docs/images/zh-Hans/

scripts/build-app.sh debug >/dev/null
open -n build/Shotpin.app --args --demo-windows "$TMP/windows" "$TMP/zh" -AppleLanguages "(zh-Hans)"
for _ in $(seq 1 60); do [ -f "$TMP/windows/report.txt" ] && break; sleep 1; done
cat "$TMP/windows/report.txt"; echo
cp "$TMP/windows"/{settings,permission,menu,menu-history}.png docs/images/zh-Hans/

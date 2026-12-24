#!/bin/bash
# Regenerate every image used by the README and the user guide.
#   docs/images/           language-neutral scenes, rendered offscreen over a synthetic desktop
#   docs/images/zh-Hans/   scenes with Chinese UI text
#   docs/images/<lang>/    real captures of Shotpin's own windows and menus, in Chinese and in
#                          English (needs the debug app and Screen Recording access)
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
TMP="$ROOT/build/guide-images"
rm -rf "$TMP"
mkdir -p "$TMP" docs/images/zh-Hans docs/images/en

SHOTPIN_DEMO_DIR="$ROOT/docs/images" scripts/test.sh >/dev/null
SHOTPIN_DEMO_DIR="$TMP/zh" SHOTPIN_DEMO_LANG=zh-Hans scripts/test.sh >/dev/null
cp "$TMP/zh/record.png" "$TMP/zh/record-toolbar.png" docs/images/zh-Hans/

scripts/build-app.sh debug >/dev/null
for LANGUAGE in zh-Hans en; do
  OUT="$TMP/windows-$LANGUAGE"
  open -n build/Shotpin.app --args --demo-windows "$OUT" "$ROOT/docs/images" -AppleLanguages "($LANGUAGE)"
  for _ in $(seq 1 60); do [ -f "$OUT/report.txt" ] && break; sleep 1; done
  cat "$OUT/report.txt"; echo
  grep -q '^done$' "$OUT/report.txt" || { echo "capture failed for $LANGUAGE" >&2; exit 1; }
  cp "$OUT"/{settings,settings-shortcuts,permission,menu,menu-history}.png "docs/images/$LANGUAGE/"
  # Only produced on a Mac where another app holds one of the shortcuts (Snipaste running, say).
  [ -f "$OUT/menu-conflict.png" ] && cp "$OUT/menu-conflict.png" "docs/images/$LANGUAGE/"
done

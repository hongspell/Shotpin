#!/bin/bash
# Run unit tests with Command Line Tools only (no Xcode).
# The Swift Testing macro plugin is not on the default plugin path of a CLT install.
set -euo pipefail
cd "$(dirname "$0")/.."
PLUGINS="$(dirname "$(xcrun --find swiftc)")/../lib/swift/host/plugins/testing"
ARGS=()
if [ -d "$PLUGINS" ]; then ARGS=(-Xswiftc -plugin-path -Xswiftc "$PLUGINS"); fi
swift test "${ARGS[@]}" "$@"

#!/usr/bin/env bash
# Builds Usage Ping, puts it in ~/Applications, and opens it. Needs Xcode and macOS 26.
# Options go to `usage-ping install`, such as --only claude,codex.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
app="$HOME/Applications/Usage Ping.app"
build="$(mktemp -d)"
trap 'rm -rf -- "$build"' EXIT

new="$build/Usage Ping.app"
mkdir -p "$new/Contents/MacOS" "$HOME/Applications"
cp "$here/Info.plist" "$new/Contents/Info.plist"
xcrun swiftc -O -swift-version 5 -target "$(uname -m)-apple-macosx26.0" \
  "$here"/Sources/*.swift -o "$new/Contents/MacOS/UsagePing"
codesign --force --sign - "$new"

"$here/../../scripts/usage-ping" install "$@"
pkill -x UsagePing 2>/dev/null && sleep 1 || true
rm -rf -- "$app"
mv -- "$new" "$app"
open "$app"
echo "Opened $app. Look for it in the menu bar."

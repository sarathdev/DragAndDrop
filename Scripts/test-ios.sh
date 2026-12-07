#!/bin/sh
# Runs every test target, including the UIKit and Objective-C ones, on an
# iOS simulator. `swift test` only covers DragAndDropCore, because UIKit
# does not exist on macOS.
#
# Usage: Scripts/test-ios.sh
set -eu

cd "$(dirname "$0")/.."

SCHEME=$(xcodebuild -list -json 2>/dev/null | python3 -c '
import json, sys
data = json.load(sys.stdin)
schemes = (data.get("workspace") or data.get("project") or {}).get("schemes", [])
preferred = [s for s in schemes if s.endswith("-Package")] or schemes
print(preferred[0] if preferred else "")
')
if [ -z "$SCHEME" ]; then
    echo "error: no scheme found. Run this from a checkout of the package." >&2
    exit 1
fi

SIMULATOR=$(xcrun simctl list devices available | grep -E "^ +iPhone" | head -n 1 | grep -oE "[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}")
if [ -z "$SIMULATOR" ]; then
    echo "error: no available iPhone simulator. Install one in Xcode > Settings > Components." >&2
    exit 1
fi

echo "Scheme: $SCHEME"
echo "Simulator: $SIMULATOR"
xcodebuild test -scheme "$SCHEME" -destination "id=$SIMULATOR"

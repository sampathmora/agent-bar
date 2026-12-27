#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="${CONFIG:-debug}"
BUILD_DIR="$ROOT/.build/$CONFIG"
APP="$ROOT/dist/Lookout.app"

cd "$ROOT"
swift build -c "$CONFIG"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Helpers"

cp "$BUILD_DIR/Lookout" "$APP/Contents/MacOS/Lookout"
cp "$BUILD_DIR/agent-bridge" "$APP/Contents/MacOS/agent-bridge"
cp "$BUILD_DIR/agent-bridge" "$APP/Contents/Helpers/agent-bridge"
cp "$ROOT/Sources/Lookout/Info.plist" "$APP/Contents/Info.plist"

chmod +x "$APP/Contents/MacOS/Lookout" "$APP/Contents/MacOS/agent-bridge" "$APP/Contents/Helpers/agent-bridge"

echo "Built $APP"

#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="${CONFIG:-debug}"
BUILD_DIR="$ROOT/.build/$CONFIG"
APP="$ROOT/dist/Lookout.app"
INFO_PLIST="$APP/Contents/Info.plist"

# Keep these in sync with the Lookout application target in project.yml.
EXECUTABLE_NAME="Lookout"
PRODUCT_NAME="Lookout"
PRODUCT_BUNDLE_IDENTIFIER="app.lookout.Lookout"
DEVELOPMENT_LANGUAGE="en"

cd "$ROOT"
swift build -c "$CONFIG"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Helpers"

cp "$BUILD_DIR/Lookout" "$APP/Contents/MacOS/Lookout"
cp "$BUILD_DIR/agent-bridge" "$APP/Contents/MacOS/agent-bridge"
cp "$BUILD_DIR/agent-bridge" "$APP/Contents/Helpers/agent-bridge"
cp "$ROOT/Sources/Lookout/Info.plist" "$INFO_PLIST"

# Sources/Lookout/Info.plist keeps Xcode $(...) placeholders so Xcode builds
# can substitute them. The SwiftPM packaging path must expand them itself.
if [[ -x /usr/libexec/PlistBuddy ]]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleExecutable $EXECUTABLE_NAME" "$INFO_PLIST"
  /usr/libexec/PlistBuddy -c "Set :CFBundleName $PRODUCT_NAME" "$INFO_PLIST"
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $PRODUCT_BUNDLE_IDENTIFIER" "$INFO_PLIST"
  /usr/libexec/PlistBuddy -c "Set :CFBundleDevelopmentRegion $DEVELOPMENT_LANGUAGE" "$INFO_PLIST"
else
  tmp="$(mktemp "${TMPDIR:-/tmp}/lookout-info.XXXXXX")"
  sed \
    -e "s/\$(EXECUTABLE_NAME)/${EXECUTABLE_NAME}/g" \
    -e "s/\$(PRODUCT_NAME)/${PRODUCT_NAME}/g" \
    -e "s/\$(PRODUCT_BUNDLE_IDENTIFIER)/${PRODUCT_BUNDLE_IDENTIFIER}/g" \
    -e "s/\$(DEVELOPMENT_LANGUAGE)/${DEVELOPMENT_LANGUAGE}/g" \
    "$INFO_PLIST" > "$tmp"
  mv "$tmp" "$INFO_PLIST"
fi

if grep -F -q '$(' "$INFO_PLIST"; then
  echo "error: $INFO_PLIST still contains unsubstituted build variables:" >&2
  grep -F '$(' "$INFO_PLIST" >&2 || true
  exit 1
fi

chmod +x "$APP/Contents/MacOS/Lookout" "$APP/Contents/MacOS/agent-bridge" "$APP/Contents/Helpers/agent-bridge"

if command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$APP"
fi

echo "Built $APP"

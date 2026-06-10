#!/bin/bash
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

swift build -c release --product HUSH

APP=dist/HUSH.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/HUSH "$APP/Contents/MacOS/HUSH"
cp App/SupportFiles/Info.plist "$APP/Contents/Info.plist"
cp Scripts/install-driver.sh "$APP/Contents/Resources/install-driver.sh"
# Bundle the driver so the in-app Install button works without the repo.
if [ -d Driver/dist/HUSH.driver ]; then
  cp -R Driver/dist/HUSH.driver "$APP/Contents/Resources/HUSH.driver"
fi
codesign --force --deep -s - "$APP"
echo "OK: $APP — launch with: open $APP"

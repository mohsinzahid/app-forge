#!/bin/bash
# Builds HUSH.driver from pinned BlackHole source (GPL-3.0 — personal use only;
# see the design spec: rewrite from Apple's NullAudio sample before any
# distribution). Compiles directly with clang — no Xcode required (CLT only).
set -euo pipefail
cd "$(dirname "$0")"

PIN_TAG="v0.6.1"
if [ ! -d BlackHole ]; then
  git clone --depth 1 --branch "$PIN_TAG" https://github.com/ExistentialAudio/BlackHole.git \
    || git clone https://github.com/ExistentialAudio/BlackHole.git
fi

SRC=BlackHole/BlackHole
rm -rf build dist
mkdir -p build

clang -bundle -O2 \
  -framework CoreAudio -framework CoreFoundation -framework Accelerate \
  -DkDriver_Name='"HUSH"' \
  -DkPlugIn_BundleID='"com.hush.driver"' \
  -DkPlugIn_Icon='"hush.icns"' \
  -o build/HUSH \
  "$SRC/BlackHole.c"

APP=dist/HUSH.driver
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp build/HUSH "$APP/Contents/MacOS/HUSH"
cp "$SRC/BlackHole.icns" "$APP/Contents/Resources/hush.icns"

# Instantiate the Info.plist template (xcodebuild would normally fill these).
sed -e 's/${EXECUTABLE_NAME}/HUSH/g' \
    -e 's/$(PRODUCT_BUNDLE_IDENTIFIER)/com.hush.driver/g' \
    -e 's/${PRODUCT_NAME}/HUSH/g' \
    -e 's/$(MARKETING_VERSION)/0.6.1/g' \
    "$SRC/BlackHole.plist" > "$APP/Contents/Info.plist"

codesign --force --deep -s - "$APP"
echo "OK: Driver/dist/HUSH.driver (device will appear as 'HUSH 2ch')"

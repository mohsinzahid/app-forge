#!/bin/bash
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$REPO/Driver/dist/HUSH.driver"
# When run from inside HUSH.app's Resources, fall back to the bundled copy.
if [ ! -d "$SRC" ] && [ -d "$(dirname "$0")/HUSH.driver" ]; then
  SRC="$(dirname "$0")/HUSH.driver"
fi
[ -d "$SRC" ] || { echo "error: build first: Driver/build-driver.sh" >&2; exit 1; }
sudo rm -rf /Library/Audio/Plug-Ins/HAL/HUSH.driver
sudo cp -R "$SRC" /Library/Audio/Plug-Ins/HAL/
sudo launchctl kickstart -kp system/com.apple.audio.coreaudiod 2>/dev/null \
  || sudo killall coreaudiod
echo "Installed. 'HUSH 2ch' should appear in Sound settings within ~5 seconds."

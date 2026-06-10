#!/bin/bash
set -euo pipefail
sudo rm -rf /Library/Audio/Plug-Ins/HAL/HUSH.driver
sudo launchctl kickstart -kp system/com.apple.audio.coreaudiod 2>/dev/null \
  || sudo killall coreaudiod
echo "HUSH.driver removed."

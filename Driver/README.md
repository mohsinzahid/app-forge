# HUSH.driver

Virtual loopback audio device ("HUSH 2ch"), vendored from
[BlackHole](https://github.com/ExistentialAudio/BlackHole) v0.6.1 (GPL-3.0),
renamed via its supported build defines and compiled directly with clang (no
Xcode needed). Personal use only — see the design spec's licensing note before
distributing anything.

- Build:     ./build-driver.sh
- Install:   ../Scripts/install-driver.sh   (admin password; restarts coreaudiod)
- Uninstall: ../Scripts/uninstall-driver.sh

The HUSH app plays processed mic audio into this device's output side; the
driver loops it to its input side, which other apps select as their microphone.

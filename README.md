# HUSH for Mac

System-wide AI noise cancellation: your mic → RNNoise + smart gate → a virtual
"HUSH 2ch" microphone you select in Zoom / FaceTime / Discord / any app.
Port of the HUSH Chrome extension; all processing is local.

## Build & install (personal use)

1. `Driver/build-driver.sh`          # clang only, no Xcode needed
2. `Scripts/build-app.sh`
3. `open dist/HUSH.app`              # grant mic access when prompted
4. Click **Install Driver…** in the HUSH menu (admin password; restarts
   coreaudiod) — or run `Scripts/install-driver.sh` yourself.
5. In your call app, pick **HUSH 2ch** as the microphone.

Strength slider = same behavior as the extension (default 75): below 30 is
pure denoising, above adds a voice-activity gate. Monitor toggle lets you hear
yourself processed.

Uninstall: `Scripts/uninstall-driver.sh`, delete `dist/HUSH.app`.

## Tests

`swift run hush-tests` — DSP math, ring buffers, WAV I/O, device enumeration
(micro harness; this machine has CLT only, so no XCTest).
`.build/debug/hush-process in.wav out.wav --strength 75` — offline listening
harness (48 kHz WAV; convert with `afconvert -f WAVE -d LEI16@48000`).

## Licensing

App code: yours. Vendored rnnoise 0.2: BSD-3-Clause. Vendored BlackHole
v0.6.1 driver: GPL-3.0 — fine for personal use; rewrite from Apple's NullAudio
sample (or accept GPL) before distributing. See
`docs/superpowers/specs/2026-06-10-hush-mac-noise-cancellation-design.md`.

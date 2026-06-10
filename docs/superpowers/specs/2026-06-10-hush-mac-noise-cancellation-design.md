# HUSH for Mac — System-Wide Noise Cancellation — Design Spec

Date: 2026-06-10
Status: Approved (design approved by user; spec transcribes the approved design)

## Purpose

Port the HUSH Chrome extension (RNNoise-based microphone noise cancellation,
analyzed from `~/Downloads/chrome`) to macOS as a system-wide app. The Chrome
extension only works for websites because it hijacks `getUserMedia`; the Mac
app must clean the microphone for **every** app (FaceTime, Zoom, Discord, OBS,
browsers) by presenting a virtual microphone device.

**User decisions (locked):**
- Architecture: custom virtual microphone (Krisp-style), no BlackHole dependency
- Engine: RNNoise (native C build of `xiph/rnnoise`), exact algorithm parity
  with the extension's worklet
- Distribution: personal use on this Mac only — ad-hoc signing, no
  notarization, no installer package

## Success criteria

1. A device named **"HUSH 2ch"** (name prefix "HUSH") appears in System
   Settings → Sound and in apps' mic pickers after a one-time driver install.
2. Selecting it in any app yields the user's physical mic audio with
   background noise removed, with the same perceived behavior as the Chrome
   extension at the same strength setting.
3. Added latency ≤ ~30 ms; CPU ≤ ~2% on Apple Silicon.
4. If processing fails or starves, raw mic audio passes through — a call is
   never silenced.

## Architecture

Two components:

```
Physical mic
   │  (AVAudioEngine input tap, converted to 48 kHz mono Float32)
   ▼
HUSH.app  — menu bar app (SwiftUI MenuBarExtra, no dock icon)
   │  ring buffer → 480-sample frames → RNNoise + VAD gate (see DSP spec)
   ▼  (output AudioUnit pinned by device UID)
HUSHDriver.driver — AudioServerPlugIn at /Library/Audio/Plug-Ins/HAL/
   │  (loopback ring buffer: device output stream → device input stream)
   ▼
"HUSH Microphone" input stream — selected as mic by any app
```

### Component 1: HUSHDriver.driver (C)

- AudioServerPlugIn vendored from BlackHole (GPL-3.0), pinned at a known tag
  and renamed via its supported build-time defines (`kDriver_Name="HUSH"`,
  custom bundle ID). Rationale: battle-tested on current macOS releases,
  drastically de-risks the hardest component. GPL-3.0 is acceptable because
  this build is personal-use only (GPL obligations trigger on distribution);
  if the app is ever distributed, the driver must be rewritten from Apple's
  permissive NullAudio sample or GPL compliance accepted. Device will appear
  as "HUSH 2ch".
- One device, displayed as `HUSH 2ch`; the app locates it by name prefix
  `HUSH` (and its UID once discovered).
- Fixed format: 48 000 Hz, 2 channels, Float32 interleaved. One output stream
  and one input stream sharing a loopback ring buffer (~16 384 frames). What
  the app plays to the output stream is what other apps read from the input
  stream. Silence (zeros) when nothing is being written.
- No custom properties, no controls beyond required ones (master volume/mute
  may be stubbed as no-ops that report fixed values).
- Signed ad-hoc (`codesign -s -`). Installed by `Scripts/install-driver.sh`:
  copy bundle to `/Library/Audio/Plug-Ins/HAL/`, `sudo killall coreaudiod`
  (relaunches automatically). `Scripts/uninstall-driver.sh` reverses it.

### Component 2: HUSH.app (Swift, SwiftUI)

Targets macOS 14+ (dev machine runs macOS 26.2). Subsystems:

**AudioEngine/**
- `MicCapture`: AVAudioEngine with input node tap on the selected physical
  mic; AVAudioConverter to 48 kHz mono Float32 regardless of hardware format.
- `NoiseProcessor`: the DSP core (spec below). Pure Swift/C, no Audio API
  dependencies, unit-testable.
- `VirtualMicSink`: output AudioUnit (or second AVAudioEngine) bound to the
  HUSH device by UID; pulls processed frames from the output ring buffer.
- `MonitorSink`: optional player routing processed audio to the default
  output device (both ears), Chrome "monitor" parity.
- `EngineCoordinator`: owns the pipeline, handles device hot-plug,
  coreaudiod restarts, and config changes; publishes metrics and state.

**RNNoise/**
- Vendored `xiph/rnnoise` C sources (BSD-3-Clause) built as an SPM C target,
  thin Swift wrapper (`create/destroy/processFrame` + frame size).

**UI/**
- MenuBarExtra popover: master enable toggle; strength slider 0–100
  (default 75); physical mic picker (first entry "System Default", follows
  the system default input); monitor toggle; live meter (reduction dB +
  VAD probability); driver status row (Installed ✓ / Install… button that
  runs the install script with admin privileges via osascript); launch at
  login (SMAppService); quit.
- Settings persisted in UserDefaults: `enabled`, `strength`, `micUID`,
  `monitor`, `launchAtLogin`.
- App needs `NSMicrophoneUsageDescription`; first run triggers the TCC mic
  prompt.

## DSP specification (exact parity with the extension worklet)

Constants extracted from `src/worklet/noise-processor.js` of the extension:

- Frame size: 480 samples (10 ms @ 48 kHz), RNNoise's required size.
- Ring buffers: input and output, power-of-two ≥ 4096 samples.
- Scale in: ×32768 before `rnnoise_process_frame` (it expects 16-bit-range
  floats); scale out: ×1/32768.
- `rnnoise_process_frame` returns VAD probability v ∈ [0,1].
- VAD smoothing (per frame):
  - rising: `vadSmoothed = vadSmoothed*0.3 + v*0.7`
  - falling: `vadSmoothed = vadSmoothed*0.92 + v*0.08`
- Gate, from strength s ∈ [0,100], n = s/100:
  - n < 0.3 → target gain L = 1 (denoise only, no gate)
  - n ≥ 0.3 → threshold `T = 0.2 + (n−0.3)×0.57`
    - if `vadSmoothed > T` → L = 1
    - else `p = vadSmoothed/T`, `c = 0.3 + n×0.7`,
      `L = max(p×(1−c) + (1−c), 0)`
- Gate gain smoothing:
  - rising: `gateGain += 0.4×(L−gateGain)`
  - falling: `gateGain += 0.08×(L−gateGain)`
  - snap: `gateGain < 0.002 → 0`
- Output sample = denoised sample × gateGain (mono; duplicated to both
  device channels).
- Metrics every 8 frames (~80 ms): input RMS dB, output RMS dB,
  `reduction = max(0, in−out)`, vadSmoothed. (−96 dB floor for silence.)
- Underrun behavior: if the output ring lacks a full block, emit the raw
  input block instead (passthrough, never silence).
- Disabled behavior: `enabled == false` → bit-exact passthrough.

## Error handling

| Condition | Behavior |
|---|---|
| Driver not installed | App runs; UI shows Install button; monitor mode still works |
| Mic unplugged / device vanished | Fall back to system default input; UI note |
| coreaudiod restart / device list change | EngineCoordinator tears down and rebinds engines |
| RNNoise init failure | Passthrough mode + error state in UI |
| Output ring starvation | Per-block raw passthrough (DSP spec) |

## Testing

1. **Unit (XCTest)**: gate math (thresholds at s=0/29/30/75/100), VAD
   smoothing asymmetry, snap-to-zero, ring buffer wrap, passthrough when
   disabled.
2. **CLI harness** (`hush-process` target): WAV in → WAV out using the same
   `NoiseProcessor`, for listening tests and regression comparison.
3. **Manual**: driver visible in Audio MIDI Setup; record from "HUSH
   Microphone" in QuickTime with strength 0/75/100; live FaceTime or Meet
   call; monitor-mode latency feel check.

## Project layout

```
hush-mac/
  Driver/            # C AudioServerPlugIn → HUSHDriver.driver
  App/
    AudioEngine/     # MicCapture, NoiseProcessor, VirtualMicSink, MonitorSink, EngineCoordinator
    RNNoise/         # vendored xiph/rnnoise + Swift wrapper
    UI/              # MenuBarExtra views, settings
  Scripts/           # install-driver.sh, uninstall-driver.sh
  Tests/             # unit tests + CLI harness fixtures
  docs/superpowers/specs/
```

## Changelog / execution deviations (2026-06-10)

Environment: this Mac has Command Line Tools only (no Xcode). Adaptations:

1. **Tests**: XCTest and swift-testing modules are unavailable without Xcode.
   Tests run via a micro harness (`swift run hush-tests`) with the same cases
   the plan specified. 21 passing, 1 skip (HUSH-device check until the driver
   is installed).
2. **Driver build**: `xcodebuild` unavailable → `Driver/build-driver.sh`
   compiles BlackHole.c directly with clang (`-framework CoreAudio
   -framework CoreFoundation -framework Accelerate`), instantiates the
   Info.plist template, assembles `HUSH.driver`, ad-hoc signs.
3. **rnnoise 0.2 ARM fix**: the release tarball omits Opus's `os_support.h`,
   breaking the NEON path; added a shim header providing
   OPUS_COPY/OPUS_MOVE/OPUS_CLEAR. No vendored sources modified.
4. **WAV writer** rounds at the 32768 scale (plan's truncate-at-32767 failed
   the roundtrip tolerance).
5. **NoiseGate boundary test** expectation corrected (the first update already
   moves gateGain 1 → 0.9788); implementation matches the worklet exactly.
6. **HUSH.driver is bundled** into `HUSH.app/Contents/Resources` so the in-app
   "Install Driver…" button works without the repo checkout.
7. **Driver installation deferred to the user** (needs an admin password; no
   sudo available to the agent session).

## Out of scope (v1)

DeepFilterNet engine option, per-app enable/disable (HAL client PID
awareness), speaker-side denoising, notarized installer/updates, App Store.
The `NoiseProcessor` interface is the seam for future engines.

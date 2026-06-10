# HUSH — Noise Cancellation (Chrome extension)

AI-powered microphone noise cancellation for any website. Privacy-first: all
processing happens locally in the browser — the extension makes zero network
calls. This is the original extension that [hush-mac](../hush-mac/) ports to
macOS system-wide.

## Install (unpacked)

1. Open `chrome://extensions`
2. Enable **Developer mode** (top right)
3. **Load unpacked** → select this `hush-chrome` folder
4. Toggle the popup with the toolbar icon or **Alt+Shift+H**

Works on any site that uses your microphone (Google Meet, Zoom web, Discord
web, …). Requires Chrome 111+.

## How it works

The MAIN-world content script wraps `navigator.mediaDevices.getUserMedia`.
When a site requests your mic, HUSH takes the real stream first and returns a
cleaned one:

```
real mic stream → MediaStreamSource → AudioWorklet("noise-processor")
                → MediaStreamDestination → handed to the website
```

- **Engine**: RNNoise compiled to WebAssembly
  ([@shiguredo/rnnoise-wasm](https://github.com/shiguredo/rnnoise-wasm),
  Apache-2.0), inlined into `src/worklet/noise-processor.js` — hence the file
  size. Audio runs at 48 kHz in 480-sample (10 ms) frames.
- **Strength slider (0–100, default 75)**: below 30 is pure RNNoise
  denoising; from 30 up, a voice-activity gate layers on top — RNNoise's VAD
  probability is smoothed (fast attack / slow release so word onsets aren't
  clipped) and compared against a threshold that rises with strength. At 100
  it behaves like a hard gate.
- **Monitor**: routes your processed mic to both ears so you can hear the
  effect.
- **Resilience**: if the worklet fails or buffers underrun, the raw stream
  passes through — a call is never silenced. Video tracks are untouched.
- The ISOLATED-world bridge syncs settings (`chrome.storage`) to the MAIN
  world via DOM events; per-site disable is supported.

## Files

| Path | Role |
|---|---|
| `manifest.json` | MV3 manifest |
| `src/content/main-world.js` | `getUserMedia` wrapper + audio pipeline |
| `src/content/bridge.js` | ISOLATED↔MAIN world settings bridge |
| `src/worklet/noise-processor.js` | AudioWorklet + inlined RNNoise WASM + gate |
| `src/popup/` | React popup UI (minified build) |
| `src/background/service-worker.js` | badge/state |

Note: the JS here is the built/minified extension as loaded by Chrome; there
is no separate build pipeline in this folder.

## Third-party

RNNoise WASM build: Apache-2.0 (Shiguredo). RNNoise itself: BSD-3-Clause
(Xiph.Org). Popup bundles React (MIT).

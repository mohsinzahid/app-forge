# app-forge 🔨

Apps and tools I build and ship — each project lives in its own folder with
its own README, build instructions, and design docs.

## Projects

| Project | What it is | Platform | Status |
|---|---|---|---|
| [hush-mac](hush-mac/) | HUSH — system-wide AI noise cancellation (RNNoise + smart voice gate → virtual microphone) | macOS 14+ | ✅ Working |
| [hush-chrome](hush-chrome/) | HUSH — the original browser extension: mic noise cancellation for any website via a `getUserMedia` AudioWorklet pipeline | Chrome 111+ | ✅ Working |

## Why one repo?

This is a forge, not a museum: new apps land here as folders, share conventions
(spec → plan → tested implementation), and stay easy to find. Bigger projects
may graduate to their own repos later.

## Licensing

Original code in this repository is MIT licensed (see [LICENSE](LICENSE)).
Vendored third-party components keep their own licenses — each project's
README documents them (e.g. `hush-mac` vendors rnnoise under BSD-3-Clause and
builds its virtual-mic driver from GPL-3.0 BlackHole sources fetched at build
time; prebuilt driver binaries are intentionally not distributed here).

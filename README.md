<div align="center">
  <img src="assets/kuroko_hero.jpg" alt="Kuroko — Capture-Invisible macOS Live Chat HUD for OBS" width="100%" />
  <br /><br />
  <h1>Kuroko (黒子)</h1>
  <p><strong>Capture-invisible macOS YouTube Live Chat HUD for OBS streamers — derived from <a href="https://github.com/mangowhoiscloud/rikugan">Rikugan</a>'s stealth NSPanel architecture, with instant live Exposure/Stealth switching via full CGWindowID recreation.</strong></p>
  <p>
    <strong>English</strong> | <a href="README.ko.md">한국어</a>
  </p>
  <p>
    <img src="https://img.shields.io/badge/macOS-14.2%2B%20Apple%20Silicon-000000?style=flat-square&logo=apple" alt="macOS 14.2+" />
    <img src="https://img.shields.io/badge/Swift-AppKit%20%2B%20SwiftUI%20%2B%20WebKit-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift" />
    <img src="https://img.shields.io/badge/OBS%20Stealth-ScreenCaptureKit%20Verified-0EA5E9?style=flat-square" alt="ScreenCaptureKit Verified" />
    <img src="https://img.shields.io/badge/License-MIT-22C55E?style=flat-square" alt="MIT License" />
  </p>
</div>

---

## Overview

In kabuki theater, a **Kuroko (黒子)** stands right on stage assisting the performer while remaining invisible to the audience.

**Kuroko** floats your YouTube Live chat directly above every app and full-screen Space on macOS without appearing in OBS `Display Capture` (ScreenCaptureKit), Zoom, or Google Meet. Whenever you actually want viewers to see the chat on stream, one click (or `⌃⌥S`) switches between **Stealth** and **Exposed** live—without restarting OBS or losing your chat feed.

### Built & Demonstrated Live on YouTube (`21:55–23:02`)

Kuroko was built live on air during a YouTube stream and demonstrated on the spot starting at [**21:55**](https://www.youtube.com/watch?v=Y6Dv98GTu38&t=1315s):

- [`21:55`](https://www.youtube.com/watch?v=Y6Dv98GTu38&t=1315s) — Unveiling the freshly built chat HUD invisible to both OBS broadcast capture and system screenshots
- [`22:27`](https://www.youtube.com/watch?v=Y6Dv98GTu38&t=1347s) — Showing the floating chat window visible locally on the streamer's display while absent from the OBS stream
- [`22:57`](https://www.youtube.com/watch?v=Y6Dv98GTu38&t=1377s) — Explaining how Kuroko derives from [Rikugan](https://github.com/mangowhoiscloud/rikugan)'s capture-invisible panel architecture

<p align="center">
  <a href="https://www.youtube.com/watch?v=Y6Dv98GTu38&t=1315s">
    <img src="https://i.ytimg.com/vi/Y6Dv98GTu38/maxresdefault.jpg" alt="Watch Kuroko Live Stream Introduction and Demo (starts at 21:55)" width="92%" />
  </a>
</p>

### Live OBS Stealth vs Exposure Proof (`1080p H.264`, 1.9 MB)

Click the preview below to watch [`assets/kuroko_demo.mp4`](https://github.com/mangowhoiscloud/kuroko/raw/main/assets/kuroko_demo.mp4) — Kuroko sits visibly in the top-right corner of the desktop while remaining completely absent inside the OBS Display Capture preview, then toggles Exposure/Stealth live:

<p align="center">
  <a href="https://github.com/mangowhoiscloud/kuroko/raw/main/assets/kuroko_demo.mp4">
    <img src="assets/kuroko_demo_poster.jpg" alt="Watch Kuroko Live OBS Stealth Demo Video" width="92%" />
  </a>
</p>

### Floating Chat HUD Preview (Masked Replay Feed)

<p align="center">
  <img src="assets/kuroko_demo.gif" alt="Kuroko Floating Live Chat HUD Demo" width="92%" />
</p>

---

## Why Full `CGWindowID` Recreation Matters

Simply toggling `NSWindow.sharingType` from `.readOnly` back to `.none` in place is **not reliable** while an active OBS ScreenCaptureKit `SCStream` session is already capturing that window—WindowServer can retain the previously-exposed SwiftUI/WebKit surface on the same `CGWindowID`.

Kuroko solves this deterministically:
1. **Stealth by default**: Launches as a borderless, non-activating `NSPanel` (`canBecomeKey = false`, `hasShadow = false`, `title = ""`, `sharingType = .none`, fail-closed at startup).
2. **Clean panel swap on toggle**: Switching between **Exposed** and **Stealth** destroys the old `NSPanel` (`orderOut` + `close`, invalidating the old `CGWindowID`) and spawns a fresh `NSPanel` born with the target `sharingType` at the exact same frame—so active OBS `SCStream` captures drop the exposed window on the very next frame.
3. **Hardware-verified stealth**: Includes [`src/VerifyStealth.swift`](src/VerifyStealth.swift) to verify `kCGWindowSharingState == 0` and `0` leaked border pixels against macOS `SCScreenshotManager`.

> **macOS Built-in Recording Note**: Apple's built-in `Shift+Cmd+5` (`ReplayKitRecording`) runs with internal system entitlements that intentionally ignore `NSWindow.sharingType = .none`. Third-party ScreenCaptureKit apps (OBS Display Capture, Zoom, Meet, Discord) and CLI `screencapture -v` strictly honor stealth mode.

---

## Features

- **Zero-dependency native macOS app**: Pure Swift (`AppKit` + `SwiftUI` + `WebKit`), single `.app` bundle, zero Electron or Python runtime.
- **Auto-detect YouTube Live**: Pass `--channel UC...` once (persisted in `UserDefaults`) or `KUROKO_CHANNEL_ID`, and Kuroko polls `/channel/<id>/live` automatically until your stream goes live.
- **Instant Stealth / Exposure toggle**: Top-bar pill (`화면 비노출` / `화면 노출`) or `⌃⌥S` switches live with unmistakable cyan vs coral border feedback.
- **Click-through & opacity control**: Toggle mouse pass-through (`⌃⌥X`), translucent glass vs solid surface (`⌃⌥O`), collapse to a slim top bar, or hide completely (`⌃⌥C`).
- **Masked Replay Demo mode**: Test layout and OBS capture behavior offline using anonymized sample chat messages (`--replay-demo` or clicking the status badge).

---

## Quickstart

### Prerequisites
- **macOS 14.2+**
- **Xcode Command Line Tools** (`swiftc`)

### Build & Run

```bash
git clone https://github.com/mangowhoiscloud/kuroko.git
cd kuroko

# Compile Kuroko.app and VerifyStealth
bash build.sh

# Launch with your YouTube channel ID (remembered for future launches)
open -a ./Kuroko.app --args --channel UCxxxxxxxxxxxxxxxxxxxxxx

# Or launch directly with a specific live video ID
open -a ./Kuroko.app --args --video YOUR_VIDEO_ID

# Or test offline with the bundled masked replay chat
open -a ./Kuroko.app --args --replay-demo
```

### Verify Zero Capture Leakage

While `Kuroko.app` is running in Stealth mode:

```bash
./.build/VerifyStealth
```

Expected output:

```json
{
  "cgSharingState" : 0,
  "cgWindowFoundOnScreen" : true,
  "sckHudBorderPixels" : 0,
  "sckScreenshotSucceeded" : true,
  "stealthVerified" : true
}
```

---

## Global Hotkeys

| Shortcut | Action |
| :--- | :--- |
| `⌃⌥ C` | Hide / show Kuroko HUD |
| `⌃⌥ S` | Toggle Stealth (capture-invisible) vs Exposed (visible to OBS) |
| `⌃⌥ X` | Toggle click-through mode |
| `⌃⌥ O` | Toggle translucent glass vs solid background |
| `⌃⌥ L` | Reload chat / re-detect active live stream |

---

## Project Layout

```text
kuroko/
├── src/
│   ├── KurokoHUD.swift         # Stealth NSPanel, WKWebView live chat, replay feed, hotkeys
│   └── VerifyStealth.swift     # ScreenCaptureKit + CGWindowList 0-leak verifier
├── prompts/
│   ├── README.md               # Prompt & playbook authoring contract
│   └── playbooks/              # Reusable intent-based agent playbooks
├── assets/
│   ├── kuroko_hero.jpg         # Hero banner
│   ├── kuroko_hero.prompt.txt  # Hero banner prompt provenance
│   ├── kuroko_demo.mp4         # Live OBS stealth vs exposure proof video (1080p H.264, 1.9 MB)
│   ├── kuroko_demo_poster.jpg  # Video poster frame
│   ├── kuroko_demo.gif         # Floating HUD replay GIF
│   └── sample_masked_chat.json # Anonymized replay chat sample
├── .github/                    # PR & issue templates
├── AGENTS.md                   # Canonical instructions for AI coding agents
├── CLAUDE.md                   # Claude Code entrypoint (@AGENTS.md)
├── CONTEXT.md                  # Domain glossary
├── CONTRIBUTING.md             # Branch strategy, worktrees, verification gates, DCO
├── SECURITY.md                 # Vulnerability disclosure & stealth scope
├── CHANGES.md                  # Release changelog
├── VERSION                     # Canonical version pin
├── build.sh                    # Compile & ad-hoc sign Kuroko.app + VerifyStealth
├── README.md
├── README.ko.md
└── LICENSE
```

---

## Contributing, Agent Harness & Governance

- **Collaboration & Branch Strategy**: [CONTRIBUTING.md](CONTRIBUTING.md)
- **Agent Instructions & Prompt Management**: [AGENTS.md](AGENTS.md), [CLAUDE.md](CLAUDE.md), [prompts/README.md](prompts/README.md)
- **Domain Glossary**: [CONTEXT.md](CONTEXT.md)
- **Security Policy**: [SECURITY.md](SECURITY.md)
- **Changelog**: [CHANGES.md](CHANGES.md)

## Related Project

- **[Rikugan (六眼)](https://github.com/mangowhoiscloud/rikugan)** — Screen-share-invisible macOS real-time English meeting & interview HUD (pure Rust + Swift).

## License

MIT License. See [LICENSE](LICENSE).

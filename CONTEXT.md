# CONTEXT — Domain Glossary

Canonical terms used in Kuroko's code, design discussions, PRs, and agent playbooks. Keep this glossary updated whenever a new architectural boundary is introduced.

- **Stealth Mode (`화면 비노출`)** — Default panel state enforcing `NSWindow.sharingType = .none`, `hasShadow = false`, and `title = ""`. Invisible to OBS macOS Display Capture (`ScreenCaptureKit`), Zoom, Google Meet, Discord, and CLI `screencapture -v`.
- **Exposure Mode (`화면 노출`)** — Opt-in panel state (`NSWindow.sharingType = .readOnly`) signaled by a coral red border and eye badge so the streamer can temporarily show live chat on stream.
- **CGWindowID Swap** — Destroying the current `StealthChatPanel` (`orderOut` + `close`) and instantiating a brand-new `NSPanel` + `NSHostingView` born with the target `sharingType`. Required because an active OBS `SCStream` can retain a previously-exposed window's IOSurface if `sharingType` is mutated in place on the same `CGWindowID`.
- **SCStream** — macOS `ScreenCaptureKit` continuous display capture pipeline used by OBS `macOS 화면 캡쳐`. Verification of exposure toggles must hold against an active `SCStream`, not just one-shot screenshots.
- **ReplayKit Boundary** — macOS built-in `Shift+Cmd+5` GUI screen recording (`ReplayKitRecording`), which runs with Apple-internal entitlements and ignores `NSWindow.sharingType = .none`. This is an OS boundary, not a Kuroko leak.
- **Masked Replay Feed** — Offline demo mode (`--replay-demo` / `assets/sample_masked_chat.json`) that renders real-shaped chat traffic with irreversibly masked handles (`@u****`) so contributors can verify layout and OBS stealth without going live.
- **VerifyStealth** — Silent verification binary (`src/VerifyStealth.swift`) that checks `kCGWindowSharingState == 0` via `CGWindowList` and confirms `0` leaked HUD border pixels via `SCScreenshotManager`.
- **Prompt Provenance** — Co-located prompt records (`prompts/` playbooks and `assets/*.prompt.txt`) that keep agent workflows and generated media reproducible across sessions.

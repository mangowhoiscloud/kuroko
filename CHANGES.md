# Changelog

All notable changes to Kuroko are documented in this file.
Every PR that changes runtime behavior or stealth guarantees adds an entry under the target version heading explaining **what changed and why**.

## 0.1.0

- Initial public release of Kuroko (黒子), a capture-invisible macOS YouTube Live Chat HUD derived from Rikugan's stealth `NSPanel` architecture.
- Added live Exposure (`화면 노출`) <-> Stealth (`화면 비노출`) toggle via full `CGWindowID` panel recreation so active OBS ScreenCaptureKit `SCStream` sessions drop previously-exposed window surfaces on the next frame.
- Added auto-detection for YouTube Live broadcasts (`--channel` persisted to `UserDefaults` or `KUROKO_CHANNEL_ID`) and anonymized Replay Demo mode (`--replay-demo`).
- Added `VerifyStealth` (`ScreenCaptureKit` + `CGWindowList` 0-leak verifier), hero artwork, 1080p OBS demo video, and repository governance docs (`AGENTS.md`, `CLAUDE.md`, `CONTRIBUTING.md`, `CONTEXT.md`, `SECURITY.md`, `prompts/`).

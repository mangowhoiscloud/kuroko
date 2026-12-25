# Playbook: Stealth & Capture Behavior Change

## Goal
Modify Kuroko's macOS HUD window, capture visibility toggle, or WebKit overlay without breaking OBS `ScreenCaptureKit` invisibility.

## Read First
- `AGENTS.md`
- `CONTEXT.md`
- `src/KurokoHUD.swift`
- `src/VerifyStealth.swift`

## Constraints
- Default launch must remain Stealth Mode (`NSWindow.sharingType = .none`, `hasShadow = false`, `title = ""`).
- Switching between `화면 노출` and `화면 비노출` must destroy the previous `StealthChatPanel` (`CGWindowID`) and recreate a fresh panel + `NSHostingView` asynchronously on the main queue.
- Never assume `Shift+Cmd+5` (`ReplayKitRecording`) reflects OBS behavior; always verify against `ScreenCaptureKit`.
- Never draw opaque test overlays over the user's screen if OBS is actively streaming.

## Done Check
1. `bash build.sh` exits `0` with strict `codesign --verify`.
2. Launch `open -a ./Kuroko.app --args --replay-demo` and run `./.build/VerifyStealth` -> `"stealthVerified": true`, `"cgSharingState": 0`, `"sckHudBorderPixels": 0`.
3. Run a live `SCStream` `Stealth -> Exposed -> Stealth` round-trip check confirming:
   - Each transition produces a new `windowNumber`.
   - The previous exposed `windowNumber` is absent from `CGWindowList`.
   - Returning to Stealth yields `0` leaked HUD pixels on the active `SCStream`.
4. Update `CHANGES.md` if behavior changed.

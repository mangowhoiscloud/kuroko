# AGENTS.md — Kuroko Engineering Harness

Canonical instructions for every AI coding agent working on Kuroko (Claude Code, Codex, Antigravity, Cursor, Gemini CLI). `CLAUDE.md` imports this file directly; edit rules here so all runtimes stay in sync.

Read [CONTEXT.md](CONTEXT.md) before proposing architectural changes and [CONTRIBUTING.md](CONTRIBUTING.md) before opening a PR.

---

## 1. Non-Negotiable Invariants

1. **Stealth by default (fail-closed)**: `Kuroko.app` must launch with `NSWindow.sharingType = .none`, `hasShadow = false`, `title = ""`, and `canBecomeKey = false` unless `--allow-capture` is explicitly passed. Abort launch if `sharingType != .none` in stealth mode.
2. **Full `CGWindowID` swap on exposure toggle**: Never revert `replacePanel` to an in-place `panel.sharingType` mutation. Active OBS `ScreenCaptureKit` (`SCStream`) sessions can retain a previously-exposed SwiftUI/WebKit surface on the same `CGWindowID`. Always tear down the old `StealthChatPanel` asynchronously after button dispatch and create a fresh `StealthChatPanel` + `NSHostingView` born with the target `sharingType`.
3. **Zero personal data in tracked files**: Never commit local paths (`/Users/...`), personal YouTube channel IDs, API keys, or unmasked viewer handles. Channel IDs come from `--channel`, `KUROKO_CHANNEL_ID`, or `UserDefaults`.
4. **Broadcast safety during live verification**: Never draw test backdrop windows over the main display without confirming the user is not currently live-streaming. Prefer silent `VerifyStealth` (`CGWindowList` + `SCScreenshotManager`).

---

## 2. Operating Discipline (`pstack`-Inspired)

### Investigate Before Editing
- Inspect `CONTEXT.md`, `git log -n 10 --oneline`, and `src/KurokoHUD.swift` before touching code.
- Distinguish macOS OS boundaries (e.g., Apple `Shift+Cmd+5` `ReplayKitRecording` ignoring `sharingType = .none`) from real OBS `ScreenCaptureKit` regressions by measuring directly instead of guessing.

### Branch & Worktree Isolation
- Never commit directly to `main` during feature work; create a short-lived branch (`feat/`, `fix/`, `docs/`, `chore/`) from `origin/main`.
- When running parallel agents, isolate each task in its own Git worktree (`git worktree add`) so Swift `.build/` artifacts and edits never collide.
- Keep one concern per PR.

### Code Hygiene (`no-slop`)
- Keep `Kuroko` zero-dependency pure Swift (`AppKit` + `SwiftUI` + `WebKit`). Do not add Electron, Node, Python, or third-party SwiftPM packages without explicit approval.
- Avoid narrating comments that merely restate the next line of Swift; comment only **why** an OS workaround or invariant exists (such as the `SCStream` `CGWindowID` swap).
- Never silence warnings or swallow errors that protect stealth guarantees.

### Evidence-First Verification
Claim only checks you actually executed, and report exact commands and outcomes:

```bash
bash build.sh
open -a ./Kuroko.app --args --replay-demo
./.build/VerifyStealth
```

If you modify panel lifecycle, `sharingType`, `NSHostingView`, or `WKWebView`, also verify a live `SCStream` round-trip (`Stealth -> Exposed -> Stealth`) confirming the exposed `CGWindowID` disappears from `CGWindowList` and renders `0` leaked pixels.

---

## 3. Prompt & Asset Provenance Management

Structured prompts live under [`prompts/`](prompts/README.md) so workflows stay repeatable across agents and sessions:

- **Intent playbooks** (`prompts/playbooks/*.md`): Written in **Goal + Constraints + Done Check** format (`pstack` intent-based orchestration) rather than fragile step-by-step micromanagement.
- **Asset prompt provenance** (`assets/*.prompt.txt`): Every AI-generated visual asset (such as `assets/kuroko_hero.jpg`) has a sibling `.prompt.txt` file recording the exact brief used to generate it.
- Update `prompts/` and `CONTEXT.md` in the same PR whenever a new recurring workflow or invariant is introduced.

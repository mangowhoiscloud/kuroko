# Contributing to Kuroko

Thank you for contributing to Kuroko. Read [CONTEXT.md](CONTEXT.md) first for the shared architectural vocabulary and [AGENTS.md](AGENTS.md) if you are working with an AI coding agent.

## Branch Strategy

Kuroko uses a **short-lived feature branch + isolated worktree** workflow anchored on a permanently releasable `main` branch (inspired by `pstack` zero-collision worktree discipline):

```text
main (always buildable, signed, and stealth-verified)
 ├── feat/<short-topic>     # New user-facing capability
 ├── fix/<short-topic>      # Bug fix or macOS capture regression fix
 ├── docs/<short-topic>     # README, glossary, or prompt playbook updates
 └── chore/<short-topic>    # Build script, CI, or dependency maintenance
```

### Worktree & Branch Rules

1. **Always branch from latest `origin/main`**. Never develop directly on `main`.
2. **Use isolated Git worktrees for parallel tasks** (especially when running multiple AI agents simultaneously) so active edits and `.build/` outputs never collide:
   ```bash
   git worktree add ../kuroko-fix-toggle -b fix/toggle-focus origin/main
   ```
3. **One concern per PR**. Keep behavior changes, refactors, and documentation sweeps in separate PRs so each diff can be reviewed cleanly.
4. **Squash-merge into `main`** using Conventional Commits (`feat:`, `fix:`, `docs:`, `refactor:`, `chore:`) and delete the merged branch.

## Verification Gate Before Opening a PR

Claim only what you actually ran, and paste the exact command results in the PR description.

1. **Build and strict code signing**:
   ```bash
   bash build.sh
   ```
2. **Silent ScreenCaptureKit stealth check** (while `Kuroko.app` is running in Stealth Mode):
   ```bash
   open -a ./Kuroko.app --args --replay-demo
   ./.build/VerifyStealth
   ```
   Expected result: `"stealthVerified" : true`, `"cgSharingState" : 0`, `"sckHudBorderPixels" : 0`.
3. **Live `SCStream` round-trip check** (required for any PR touching panel lifecycle, `sharingType`, or `NSHostingView`/`WKWebView` setup):
   - Confirm `Stealth -> Exposed -> Stealth` creates a fresh `CGWindowID` and drops the exposed surface in OBS Display Capture immediately.
4. **Clean public hygiene check**:
   - Zero hardcoded personal paths (`/Users/...`), personal YouTube channel IDs, secrets, or unmasked viewer usernames.
   - Zero committed build outputs (`.build/`, `*.app/`).

## Commit, PR, and Release Style

- **Explain what changed and why.** The diff already shows how.
- **Keep `VERSION` and `CHANGES.md` aligned.** Any PR that changes runtime behavior either bumps `VERSION` and adds a matching `CHANGES.md` heading or notes the release PR that will.
- **Keep prompt provenance current.** If you regenerate a hero image or add a reusable agent workflow, update the matching file under `prompts/` or `assets/*.prompt.txt`.
- Use the [Pull Request template](.github/pull_request_template.md) and issue templates under `.github/ISSUE_TEMPLATE/`.

## Reporting Bugs

Include your macOS version (`sw_vers`), OBS version, reproduction steps, and whether the capture used OBS `ScreenCaptureKit` or macOS `Shift+Cmd+5`. Use the [Bug Report form](.github/ISSUE_TEMPLATE/bug_report.yml).

## License & Developer Certificate of Origin

All contributions to Kuroko are licensed under the **MIT License** (see [LICENSE](LICENSE)).

By submitting a pull request, you certify that you have the right to contribute the work under the MIT License. Prefer signing commits with `git commit -s` (`Signed-off-by: Name <email>`).

# Playbook: Pre-Release & Hygiene Check

## Goal
Verify that `main` (or a release PR) is clean, reproducible, privacy-safe, and documentation-aligned before tagging or publishing.

## Read First
- `VERSION`
- `CHANGES.md`
- `CONTRIBUTING.md`
- `README.md` and `README.ko.md`

## Constraints
- Zero hardcoded personal paths (`/Users/...`), personal YouTube channel IDs, API keys, or unmasked viewer handles in tracked files.
- Zero committed `.build/`, `*.app/`, or raw `.mov` recordings (> 10 MB).
- `VERSION`, `build.sh` (`CFBundleShortVersionString`), and `CHANGES.md` top heading must match.

## Done Check
1. `grep -rn "Users/\|UC[A-Za-z0-9_-]\{22\}" src/ build.sh README.md README.ko.md assets/sample_masked_chat.json` returns no personal leaks.
2. `bash build.sh` exits `0`.
3. `./.build/VerifyStealth` exits `0` with `"stealthVerified": true`.
4. `git status` shows only intended tracked files and clean working tree before pushing.

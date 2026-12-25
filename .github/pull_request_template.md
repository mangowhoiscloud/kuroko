## What and why

<!-- One bullet per change: what changed and why. The diff already shows how. One concern per PR. -->

-

## Linked issue

<!-- Write "Fixes #N" only if this PR resolves the issue completely. Otherwise write "Part of #N" or "Related to #N". -->

## Verification run

<!-- Paste exact commands and pass/fail output. Name any check you skipped and why. -->

```text
bash build.sh:
./.build/VerifyStealth:
```

## Checklist

- [ ] Branch is scoped to a single concern off `origin/main`.
- [ ] `bash build.sh` builds and passes strict `codesign --verify`.
- [ ] `./.build/VerifyStealth` exits 0 with `"stealthVerified": true`.
- [ ] If panel lifecycle or capture exposure changed, verified live OBS `SCStream` `Stealth -> Exposed -> Stealth` drop.
- [ ] Zero hardcoded personal paths, channel IDs, secrets, or unmasked viewer handles.
- [ ] Updated `CHANGES.md` / `VERSION` / `CONTEXT.md` / `prompts/` where applicable.

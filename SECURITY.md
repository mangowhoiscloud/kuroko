# Security Policy

## Reporting a Vulnerability

Please do **not** open a public GitHub issue for a security or privacy leak.
Report vulnerabilities privately via GitHub's private vulnerability reporting form on this repository:

https://github.com/mangowhoiscloud/kuroko/security/advisories/new

## Scope

The following issues are in scope:

- **Stealth Leakage**: Any condition where Kuroko in Stealth Mode (`화면 비노출`) leaks pixels, shadows, or window titles into third-party `ScreenCaptureKit` captures (OBS Display Capture, Zoom, Meet, Discord).
- **WebKit Injection / Origin Safety**: Any unsafe CSS/JS injection or navigation bypass inside `LiveChatWebView` that could execute unintended scripts or access local files.
- **PII / Credential Exposure**: Hardcoded personal channel IDs, unmasked viewer handles in sample fixtures, or accidental credential storage.

Out of scope: Apple's built-in `Shift+Cmd+5` (`ReplayKitRecording`), which intentionally ignores `NSWindow.sharingType = .none` at the macOS WindowServer level.

## Supported Versions

Only the latest release on `main` receives security fixes.

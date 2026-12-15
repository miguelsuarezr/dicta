# CLAUDE.md

Guidance for Claude Code (and other contributors) working in this repo.

## What this is

Dicta: voice dictation for iPhone (app + custom keyboard) and Mac (menu bar app).
Audio → Groq Whisper transcription → cleanup (Groq LLM by default, Claude Haiku optional) → text
inserted where the cursor is. SwiftUI, no third-party dependencies except one Swift package
(`KeyboardHostBundleID`, pinned to a commit in `project.yml`).

## Project setup

- The Xcode project is **generated** by XcodeGen from `project.yml`. `Dicta.xcodeproj` is
  git-ignored: never edit it by hand; edit `project.yml` and run `xcodegen generate`.
- Three targets: `Dicta` (iOS app), `DictaKeyboard` (iOS keyboard extension), `DictaMac` (macOS).
  When adding a file under `Shared/` that the keyboard needs, add it explicitly to the
  `DictaKeyboard` sources in `project.yml` (the keyboard only compiles a subset of `Shared/`).
- Signing: `DEVELOPMENT_TEAM` comes from `Config/Signing.local.xcconfig` (git-ignored, included
  by `Config/Signing.xcconfig`). Never commit a Team ID to `project.yml`.
- Bundle ID prefix `com.miguelsuarez` appears in `project.yml` and `Shared/AppConstants.swift`
  (App Group, Keychain service). They must stay in sync.

## Build

Always use `-derivedDataPath build.noindex` (never `build/`): `.noindex` keeps Spotlight from
listing duplicate copies of Dicta.

```bash
xcodegen generate
xcodebuild -project Dicta.xcodeproj -scheme DictaMac -derivedDataPath build.noindex build
xcodebuild -project Dicta.xcodeproj -scheme Dicta -destination 'generic/platform=iOS' -derivedDataPath build.noindex build
```

`scripts/renovar-iphone.sh` rebuilds, re-signs and reinstalls on a connected iPhone (free
Apple IDs expire after 7 days). There are no automated tests.

## Architecture

- **iOS keyboards can't record audio.** The keyboard (`iOS/Keyboard/`) only controls the app.
  It opens `dicta://start` once; the app (`iOS/App/SessionManager.swift`) keeps a background
  microphone session alive, records, transcribes and hands back the text.
- **Keyboard ⇄ app communication:** Darwin notifications (`Shared/DarwinNotifier.swift`) say
  "something happened"; the data travels through the App Group `UserDefaults`
  (`Shared/SharedState.swift`).
- **Pipeline:** `Shared/DictationPipeline.swift` → `GroqTranscriber` → `TextCleaner`. If cleanup
  fails, the raw transcript is inserted so dictation is never lost.
- **Mac:** `HotkeyMonitor` (hold Fn / right ⌥ / right ⌘) → `MacDictationController` →
  `TextInserter` (clipboard + simulated ⌘V, then restores the clipboard). Needs Accessibility;
  the app is not sandboxed for that reason.
- **Returning to the host app** (`iOS/App/HostAppReturner.swift`) uses private iOS APIs. Dicta
  is not intended for the App Store.

## Rules

- **API keys live only in the Keychain** (`Shared/KeychainStore.swift`). Never put keys in code,
  `UserDefaults`, logs, fixtures or commits.
- Groq is the default provider; Claude is optional. Default model names are in
  `Shared/Settings.swift`.
- Code comments and UI strings are in Spanish. Keep new ones in Spanish to match.
- The iPhone app is always light mode; the keyboard follows the system appearance
  (`iOS/Common/DictaTheme.swift`).

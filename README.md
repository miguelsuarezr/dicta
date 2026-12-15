# Dicta

[Español](README.es.md)

Voice dictation in any app, for iPhone and Mac. You speak, and clean text appears:
no filler words, proper punctuation, and your self-corrections applied.

- **iPhone:** app + custom keyboard.
- **Mac:** menu bar app. Hold a key (Fn by default), speak, and release.
- **Engine:** Whisper on Groq for transcription. Cleanup runs on Groq (free) or Claude Haiku (optional).

<!-- TODO: add screenshots or a GIF here, e.g. docs/demo.gif -->
<p align="center">
  <img src="docs/demo.gif" alt="Dicta demo" width="320">
</p>

## How it works on iPhone

iOS keyboards **can't use the microphone**, so the work is split in two:

1. On the Dicta keyboard, tap 🎤. The first time, the Dicta app opens and starts a
   *microphone session* (you'll see the orange dot).
2. Go back to your app with **◀** (top left).
3. While the session is active, tap 🎤 on the keyboard, speak, and tap ⏹. The app
   transcribes in the background and the keyboard types the text at the cursor.
4. The session ends on its own after 10 minutes without dictating. You can change the timeout in the app.

## Project layout

```
Shared/          Shared code: audio, Groq, Claude, settings, shared state
iOS/App/         iPhone app (microphone session, settings, test screen)
iOS/Keyboard/    Keyboard extension
iOS/Common/      UI shared by the iPhone app and the keyboard
macOS/           Mac app (menu bar, hotkey, paste)
Config/          Code signing settings (xcconfig)
scripts/         Helper scripts
project.yml      Project definition (XcodeGen)
```

## Getting started

### 1. Tools (one time only)

```bash
sudo xcodebuild -license accept
```

```bash
brew install xcodegen
```

### 2. Clone the repo

```bash
git clone https://github.com/miguelsuarezr/dicta.git && cd dicta
```

### 3. Signing: your Team and bundle ID prefix

The repo doesn't include anyone's signing team. Each person uses their own.

**Team.** Copy the example file and put your Team ID in it. This file is git-ignored:

```bash
cp Config/Signing.local.example.xcconfig Config/Signing.local.xcconfig
```

Your Team ID is in Xcode › Settings › Accounts (select your Apple ID; it also works with a
free account) or at https://developer.apple.com/account › Membership.

**Bundle ID prefix.** Bundle IDs must be unique, so replace `com.miguelsuarez` with your own
prefix (for example `com.yourname`) in:

- `project.yml`: `bundleIdPrefix`, every `PRODUCT_BUNDLE_IDENTIFIER`, `CFBundleURLName`, and both
  `com.apple.security.application-groups` entries;
- `Shared/AppConstants.swift`: `appGroup` and `keychainService`.

The App Group must match in both files, or the keyboard and the app won't be able to talk
to each other.

### 4. Generate and open the project

```bash
xcodegen generate && open Dicta.xcodeproj
```

`Dicta.xcodeproj` is generated and not tracked by git: edit `project.yml` and run
`xcodegen generate` again.

> With a free Apple ID, apps installed on the iPhone expire after 7 days and must be
> reinstalled. To renew, connect and unlock the iPhone and run
> `./scripts/renovar-iphone.sh`: it builds, signs, installs over the existing app (keeping
> settings and history) and tells you the expiry date. If Xcode doesn't allow the *App Group*
> with a free account, you'll need a paid developer account (USD 99/year).

### 5. iPhone

1. Connect the iPhone, select it at the top of Xcode with the **Dicta** scheme, and press ▶.
2. On the iPhone, go to Settings › General › VPN & Device Management and trust your certificate.
3. Open Dicta and paste your Groq key.
4. Go to Settings › General › Keyboard › Keyboards › Add New Keyboard › **Dicta**, and turn on
   **Allow Full Access**.

### 6. Mac

1. Choose the **DictaMac** scheme and press ▶. A 🎤 appears in the menu bar.
2. Grant the **Microphone** and **Accessibility** permissions. After granting
   Accessibility, quit and reopen Dicta.
3. In 🎤 › Settings…, paste your Groq key.
4. If you use Fn/🌐: go to System Settings › Keyboard and set "Press 🌐 key to" to
   "Do Nothing".

## API keys

| Service | Used for | Where to get it |
|---|---|---|
| Groq (required) | Free transcription and cleanup | https://console.groq.com/keys |
| Anthropic (optional) | Cleanup with Claude Haiku | https://platform.claude.com (API credits are billed separately from a Claude subscription) |

Keys are stored in the device Keychain. They are never in the code.

## Notes

- **Groq cleanup model:** defaults to `llama-3.3-70b-versatile`. If Groq retires it,
  change the name in Settings to another one from https://console.groq.com/docs/models.
- **If cleanup fails,** the raw transcript is inserted so you don't lose your dictation.
- **Not for the App Store:** the keyboard uses private iOS APIs to return you to the app
  you were typing in. Dicta is meant to be built and installed from Xcode.
- **Planned:**
  - full QWERTY keyboard;
  - press-and-hold to delete;
  - offline mode (WhisperKit);
  - per-app cleanup styles.

## License

[MIT](LICENSE) © Miguel Suarez

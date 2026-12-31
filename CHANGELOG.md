# Changelog

All notable changes to KeepAwake are documented here.

## 1.0.0 (not released yet)

### Features

- Keep the Mac awake from the menu bar, for a preset or custom time.
- Let the display sleep, or keep it on.
- Stop at a battery limit (on battery power only) or in Low Power Mode.
- Notify before a session ends, with an "Extend +30m" button.
- Start on Focus or screen sharing, and at login.
- Universal app for Intel and Apple silicon, macOS 13 or later.
- Signed in-app updates, a web installer and a Homebrew cask.

### Fixed before release

- Auto-stop notifications and the expiry icon blink did not fire.
- The battery limit stopped sessions on the charger, and was not checked at start.
- A failed start could keep the Mac awake and showed the wrong error.

### Removed

- "Allow Power Nap". It let a Mac on battery sleep while the app showed Active.

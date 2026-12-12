# LidAwake

English | [简体中文](./README.zh-CN.md)

[![Build macOS App](https://github.com/hepy-dev/lid-awake/actions/workflows/build.yml/badge.svg)](https://github.com/hepy-dev/lid-awake/actions/workflows/build.yml)
![macOS 14+](https://img.shields.io/badge/macOS-14.0%2B-111111)
![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)

A lightweight, zero-dependency native macOS menu bar app for toggling lid-closed sleep (`pmset -a disablesleep 0/1`) while keeping an eye on Personal Hotspot, network, and battery status.

<p align="center">
  <img src="./docs/preview-en.png" alt="LidAwake Light and Dark mode preview" width="650" />
</p>

Built purely with `AppKit`, `SwiftUI`, `Network`, `IOKit`, and `ServiceManagement` — no Electron, no WebView, and no third-party packages.

## Features

- **One-Click Clamshell Sleep Toggle**: Switch cleanly between normal sleep (`disablesleep 0`, monochrome `moon.zzz` icon) and awake-with-lid-closed (`disablesleep 1`, amber `sun.max.fill` icon) from the menu bar popover.
- **Zero-Permission Hotspot & Network Indicator**: Detects iPhone Personal Hotspot, Wi-Fi, Ethernet, and offline states via `NWPathMonitor` (`isExpensive`) with a `172.20.10.x` subnet fallback — without requesting Location or Wi-Fi permissions.
- **Battery Readout**: Displays current battery percentage and AC charging indicator via `IOKit`.
- **Least-Privilege Sudoers Setup**: Keeps the app running as a normal user and only grants passwordless `sudo` to two exact `pmset` commands.
- **Launch at Login**: Uses `SMAppService` with an automatic `LaunchAgent` fallback for ad-hoc signed local builds.
- **Adaptive Bilingual UI**: Automatically follows your macOS language preference (English / Simplified Chinese; overrideable via `LID_AWAKE_LANG=en` or `zh`).

## Design Decisions

- **Pure native (`AppKit` + `SwiftUI`) over Electron/WebView**: For a persistent menu bar utility, shipping a browser runtime is overkill. Compiling six Swift files directly with `swiftc` keeps the app lightweight, fast to build, and free of external dependencies.
- **Scoped `sudoers.d` whitelist instead of running as root**: The UI process always runs unprivileged. `setup-sudoers.sh` validates a temporary file with `visudo -cf` before installing `/etc/sudoers.d/lid-awake`, allowing passwordless execution of only `/usr/bin/pmset -a disablesleep 0` and `1`.
- **Zero-permission hotspot detection**: Reading Wi-Fi SSIDs on modern macOS requires Location Services permission. Checking `NWPath.isExpensive` plus the standard iPhone Personal Hotspot subnet (`172.20.10.x`) via `getifaddrs` avoids any privacy prompt.
- **Graceful Launch at Login fallback**: Locally built ad-hoc bundles can be declined by `SMAppService` on some macOS setups; falling back cleanly to a user `LaunchAgent` keeps the toggle reliable without requiring a paid Developer ID.

## Requirements

- macOS 14.0 (Sonoma) or later (Apple Silicon or Intel)
- Xcode Command Line Tools (`xcode-select --install`)

## Build & Install

```bash
git clone https://github.com/hepy-dev/lid-awake.git
cd lid-awake
./scripts/build.sh
```

`build.sh` compiles the Swift sources for your host architecture, generates `AppIcon.icns`, bundles the helper scripts inside the app, ad-hoc signs the bundle, and installs it to `/Applications/LidAwake.app`.

To build into `build/LidAwake.app` without installing to `/Applications`:

```bash
./scripts/build.sh --no-install
```

## One-Time Passwordless Permission Setup

Changing `pmset -a disablesleep` requires root privileges. Run the setup script once to install a tightly scoped rule at `/etc/sudoers.d/lid-awake`:

```bash
sudo ./scripts/setup-sudoers.sh
```

This rule only allows your current user to execute these two exact commands without a password:

```text
/usr/bin/pmset -a disablesleep 0
/usr/bin/pmset -a disablesleep 1
```

If you launch `LidAwake` before running the script, the popover detects missing permission and offers a one-click **Copy Setup Command** button pointing to the bundled script inside `LidAwake.app`.

## Uninstall

1. Switch back to normal sleep in the popover (or run `sudo pmset -a disablesleep 0`), turn off **Launch at Login**, and quit the app.
2. Remove the sudoers rule:

```bash
sudo ./scripts/uninstall-sudoers.sh
# Or, if you deleted the source directory:
sudo '/Applications/LidAwake.app/Contents/Resources/uninstall-sudoers.sh'
```

3. Delete `/Applications/LidAwake.app` (and `~/Library/LaunchAgents/com.lidawake.app.plist` if present).

## Project Structure

```text
.
├── .github/workflows/
│   └── build.yml                 # Automated macOS build & codesign verification CI
├── Resources/
│   └── Info.plist                # Menu-bar-only (LSUIElement) app bundle metadata
├── Sources/
│   ├── L10n.swift                # Zero-dependency English / Simplified Chinese localization
│   ├── main.swift                # NSStatusItem, NSPopover lifecycle & appearance sync
│   ├── PopoverView.swift         # SwiftUI popover UI & segmented sleep control
│   ├── SleepController.swift     # pmset polling/toggling & Launch at Login
│   ├── SystemMonitor.swift       # NWPathMonitor hotspot detection & IOKit battery monitor
│   └── Theme.swift               # Adaptive light/dark semantic colors & motion tokens
└── scripts/
    ├── build.sh                  # Pure swiftc build, icon generation & ad-hoc signing
    ├── generate-icon.swift       # Programmatic AppIcon.iconset renderer
    ├── setup-sudoers.sh          # Scoped sudoers installer with visudo validation
    └── uninstall-sudoers.sh      # Sudoers cleanup script
```

## Caution

Disabling system sleep keeps your Mac running even with the lid closed. Avoid placing your laptop inside an enclosed bag while `disablesleep` is set to `1` to prevent overheating or unexpected battery drain.

## License

[MIT](./LICENSE) © 2026 hepy-dev

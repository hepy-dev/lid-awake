# LidAwake

English | [简体中文](./README.zh-CN.md)

A lightweight, zero-dependency native macOS menu bar app for toggling lid-closed sleep (`pmset -a disablesleep 0/1`) while keeping an eye on Personal Hotspot, network, and battery status.

Built purely with `AppKit`, `SwiftUI`, `Network`, `IOKit`, and `ServiceManagement` — no Electron, no WebView, and no third-party packages.

## Features

- **One-Click Clamshell Sleep Toggle**: Switch cleanly between normal sleep (`disablesleep 0`, monochrome `moon.zzz` icon) and awake-with-lid-closed (`disablesleep 1`, amber `sun.max.fill` icon) from the menu bar popover.
- **Zero-Permission Hotspot & Network Indicator**: Detects iPhone Personal Hotspot, Wi-Fi, Ethernet, and offline states via `NWPathMonitor` (`isExpensive`) with a `172.20.10.x` subnet fallback — without requesting Location or Wi-Fi permissions.
- **Battery Readout**: Displays current battery percentage and AC charging indicator via `IOKit`.
- **Least-Privilege Sudoers Setup**: Keeps the app running as a normal user and only grants passwordless `sudo` to two exact `pmset` commands.
- **Launch at Login**: Uses `SMAppService` with an automatic `LaunchAgent` fallback for ad-hoc signed local builds.

> Note: The in-app popover labels are currently in Simplified Chinese.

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

Changing `pmset -a disablesleep` requires root privileges. Run the setup script once to install a tightly scoped rule at `/etc/sudoers.d/lid-awake` (validated with `visudo -cf` before installation):

```bash
sudo ./scripts/setup-sudoers.sh
```

This rule only allows your current user to execute these two exact commands without a password:

```text
/usr/bin/pmset -a disablesleep 0
/usr/bin/pmset -a disablesleep 1
```

If you launch `LidAwake` before running the script, the popover automatically detects missing permission and offers a one-click button to copy the exact `sudo` command pointing to the bundled script inside `LidAwake.app`.

## Uninstall

1. Switch back to normal sleep in the popover (or run `sudo pmset -a disablesleep 0`), turn off Launch at Login, and quit the app.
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
├── Resources/
│   └── Info.plist                # Menu-bar-only (LSUIElement) app bundle metadata
├── Sources/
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

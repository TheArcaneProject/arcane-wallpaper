# Arcane Wallpaper Engine

**A multi-monitor wallpaper manager for KDE Plasma 6.**

Part of The Arcane Project. Organise your artwork, build coordinated wallpaper sets and give each display its own personality. Designed for local-first wallpaper management, with optional Wallhaven browsing.

Current version: **1.7.0**.

## Features

- Central wallpaper library, recursive folder discovery and aspect-ratio inventory.
- Folder-backed and manual sets, companion-scene discovery, explicit display assignments and saved custom/filename sequences.
- Independent and synchronised shuffle or sequential rotation, persistent playback queues and history, countdowns and queue editing.
- Display identification and registration, including multi-monitor layouts.
- Optional seven-stage setup wizard with scene/set drafts, per-rotation choices, isolated desktop demonstration, explicit Apply and recovery for partial playback failures.
- Unified artwork-focused workspace, integrated zoom/pan preview, and custom/system/optional Arcane Core appearance controls.
- Local wallpaper folders and unauthenticated Wallhaven searches.
- KDE desktop context-menu integration; no mandatory Arcane Core dependency.

## Requirements

KDE Plasma 6, Qt 6, CMake and a C++ compiler. The native QML module provides central library, display and setup functionality. KScreen support is optional at build time and supplies display-priority information. Arch Linux / EndeavourOS is the tested installation target; other distributions may require different package names and Qt import paths.

## Install on Arch / EndeavourOS

Install build dependencies:

```sh
sudo pacman -S --needed git cmake gcc make qt6-base qt6-declarative qt6-svg libkscreen
```

Clone the repository and build the native module:

```sh
git clone https://github.com/TheArcaneProject/arcane-wallpaper.git
cd arcane-wallpaper
cmake -S native -B build/native -DARCANE_QML_INSTALL_DIR=/usr/lib/qt6/qml
cmake --build build/native --parallel 4
sudo cmake --install build/native
kpackagetool6 --type Plasma/Wallpaper --install "$PWD"
```

For an existing installation, use `--upgrade` instead of `--install` after rebuilding the native module. Back up existing Arcane and Plasma configuration before upgrading. If necessary, restart Plasma Shell (this interrupts the desktop briefly):

```sh
systemctl --user restart plasma-plasmashell.service
```

Right-click the desktop, open Plasma's wallpaper configuration and select **Arcane Wallpaper Engine** as the wallpaper type. Choose an image source. Open **Wallpaper Library** from the Arcane desktop context menu; the optional setup wizard is available in the Library. Your existing settings are not silently replaced by the wizard.

## Tests

Install Node.js alongside the build dependencies, then run:

```sh
bash scripts/test-all.sh
```

The runner builds isolated native and Qt Quick tests and runs JavaScript regressions without installing the wallpaper or changing live wallpaper configuration. See [testing](docs/testing.md).

The v1.7.0 implementation passed [CI #120](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/49223540392) (15 native/QML suites and 14 JavaScript test files), followed by seven maintainer-confirmed desktop smoke checks. Not every distribution, Qt style or physical hardware/recovery combination has been tested.

## Privacy and artwork

Local wallpaper management works without a mandatory online account. Wallhaven searches contact Wallhaven when selected. Original artwork is not modified; users supply their own images and retain responsibility for their rights to use them. Review logs and screenshots for personal paths and artwork before attaching them to issues.

## Documentation

- [v1.7.0 release notes](docs/release-1.7.0.md)
- [v1.6.1 release notes](docs/release-1.6.1.md)
- [v1.6.0 release notes](docs/release-1.6.0.md)
- [Central library](docs/central-library.md)
- [Display management](docs/display-manager.md)
- [Setup wizard](docs/setup-wizard.md)
- [Roadmap](docs/roadmap.md)

## Licence

MIT — see [LICENSE](LICENSE).

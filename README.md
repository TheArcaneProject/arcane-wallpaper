# Arcane Wallpaper Engine

**A multi-monitor wallpaper manager for KDE Plasma 6.**

Part of The Arcane Project. Organise your artwork, build coordinated wallpaper sets and give each display its own personality. Designed for local-first wallpaper management, with optional Wallhaven browsing.

Current version: **1.6.1**.

## Features

- Central wallpaper library, recursive folder discovery and aspect-ratio inventory.
- Folder-backed and manual collections, companion-set discovery and explicit display assignments.
- Independent and synchronised rotation, persistent playback queues and history, countdowns and queue editing.
- Display identification and registration, including multi-monitor layouts.
- Optional seven-stage setup wizard with preview, explicit Apply and recovery for partial playback failures.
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

The v1.6.0 implementation passed feature-branch CI #43, release-candidate CI #44, local regression tests and [main CI #45](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47961120556), with scoped real Plasma desktop acceptance. Not every distribution, Qt style or physical hardware/recovery combination has been tested.

## Privacy and artwork

Local wallpaper management works without a mandatory online account. Wallhaven searches contact Wallhaven when selected. Original artwork is not modified; users supply their own images and retain responsibility for their rights to use them. Review logs and screenshots for personal paths and artwork before attaching them to issues.

## Documentation

- [v1.6.1 release notes](docs/release-1.6.1.md)
- [v1.6.0 release notes](docs/release-1.6.0.md)
- [Central library](docs/central-library.md)
- [Display management](docs/display-manager.md)
- [Setup wizard](docs/setup-wizard.md)
- [Roadmap](docs/roadmap.md)

## Licence

MIT — see [LICENSE](LICENSE).

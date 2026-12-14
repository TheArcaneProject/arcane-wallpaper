<div align="center">
  <img src="contents/ui/icons/arcane-wallpaper.svg" width="96" alt="Arcane Wallpaper Engine emblem">

  <h1>Arcane Wallpaper Engine</h1>

  <p><strong>Your desktop. Your artwork. Your rules.</strong></p>

  <p>A free, open-source multi-monitor wallpaper manager for KDE Plasma 6.</p>

  <a href="https://github.com/TheArcaneProject/arcane-wallpaper/releases"><img alt="Latest release" src="https://img.shields.io/github/v/release/TheArcaneProject/arcane-wallpaper?color=9665c9"></a>
  <a href="https://github.com/TheArcaneProject/arcane-wallpaper/actions/workflows/tests.yml"><img alt="Automated tests" src="https://github.com/TheArcaneProject/arcane-wallpaper/actions/workflows/tests.yml/badge.svg?branch=main"></a>
  <a href="LICENSE"><img alt="MIT licence" src="https://img.shields.io/badge/licence-MIT-9665c9"></a>
  <img alt="KDE Plasma 6" src="https://img.shields.io/badge/KDE-Plasma%206-9665c9">

  <p><a href="#what-you-can-do">Features</a> · <a href="#install-on-arch--endeavouros">Installation</a> · <a href="docs/release-1.7.0.md">What's new</a> · <a href="#documentation">Documentation</a></p>
</div>

---

## One desktop. Endless possibilities.

Give each monitor its own collection, bring multiple displays together with coordinated scenes, or turn your artwork into a story that unfolds in a precise sequence. Arcane Wallpaper Engine is designed around your own library, with no mandatory account, subscription or Arcane Core dependency.

## What you can do

| | |
| --- | --- |
| **Explore your artwork** | Browse recursive wallpaper folders in a central library, filter by aspect ratio, and inspect original images with zoom and pan. |
| **Bring your displays together** | Build coordinated scenes for different display sizes, discover companion artwork and rotate displays independently or in synchronised arrangements. |
| **Tell a story** | Save custom or filename-ordered sequences, repeat them in order, and manage your upcoming playback queue without rewriting the permanent sequence. |
| **Make it yours** | Choose your own accent, system colours or optional Arcane Core integration, and adjust surface brightness and accent intensity. |
| **Stay in control** | See what's currently displaying, manage playback and intervals, and restore persistent sessions when Plasma restarts. |
| **Get started confidently** | Use the optional seven-stage wizard to review display names, folders, scenes, sets and rotation preferences, including an isolated playback demonstration before applying changes. |

Local folders and optional unauthenticated Wallhaven browsing are supported. Arcane integrates with the KDE desktop context menu.

**Current version: 1.7.0.** See the [release notes](docs/release-1.7.0.md) for upgrade instructions and validation details.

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

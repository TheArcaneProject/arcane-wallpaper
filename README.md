<div align="center">
  <img src="contents/ui/icons/arcane-wallpaper-256.png" width="112" alt="Arcane Wallpaper Engine moonlit mountain emblem">

  <h1>Arcane Wallpaper Engine</h1>

  <p><strong>Your desktop. Your artwork. Your rules.</strong></p>

  <p>A free, open-source multi-monitor wallpaper manager for KDE Plasma 6.</p>

  <a href="https://github.com/TheArcaneProject/arcane-wallpaper/releases"><img alt="Latest release" src="https://img.shields.io/github/v/release/TheArcaneProject/arcane-wallpaper?color=9665c9"></a>
  <a href="https://github.com/TheArcaneProject/arcane-wallpaper/actions/workflows/tests.yml"><img alt="Automated tests" src="https://github.com/TheArcaneProject/arcane-wallpaper/actions/workflows/tests.yml/badge.svg?branch=main"></a>
  <a href="LICENSE"><img alt="MIT licence" src="https://img.shields.io/badge/licence-MIT-9665c9"></a>
  <img alt="KDE Plasma 6" src="https://img.shields.io/badge/KDE-Plasma%206-9665c9">

  <p><a href="#what-you-can-do">Features</a> · <a href="#install-on-arch--endeavouros">Installation</a> · <a href="docs/release-1.7.1.md">Development release notes</a> · <a href="docs/screenshots.md">Screenshots</a> · <a href="#documentation">Documentation</a></p>
</div>

---

## One desktop. Endless possibilities.

Give each monitor its own collection, bring multiple displays together with coordinated scenes, or turn your artwork into a story that unfolds in a precise sequence. Arcane Wallpaper Engine is designed around your own library, with no mandatory account, subscription or Arcane Core dependency.

![Nightshade Aurora artwork synchronised across an ultrawide and widescreen KDE Plasma desktop](docs/screenshots/desktop-aurora.webp)

## What you can do

| | |
| --- | --- |
| **Explore your artwork** | Browse recursive wallpaper folders in a central library, filter by aspect ratio, and inspect original images with zoom and pan. |
| **Bring your displays together** | Build coordinated scenes for different display sizes, discover companion artwork and rotate displays independently or in synchronised arrangements. |
| **Tell a story** | Save custom or filename-ordered sequences, repeat them in order, and manage your upcoming playback queue without rewriting the permanent sequence. |
| **Make it yours** | Choose your own accent, system colours or optional Arcane Core integration, and adjust surface brightness and accent intensity. |
| **Stay in control** | See what's currently displaying, manage playback and intervals, and restore persistent sessions when Plasma restarts. |
| **Get started confidently** | Use the optional adaptive wizard to review display names, source folders, scenes, sets and rotation preferences before applying changes. |

Local folders and optional unauthenticated Wallhaven browsing are supported. Arcane integrates with the KDE desktop context menu.

**Latest published version: 1.7.0.** This development branch is preparing the next release; the screenshots below show the development build. See the [candidate notes](docs/release-1.7.1.md) and the [published release notes](docs/release-1.7.0.md).

## In action

| Library | Multi-monitor sets |
| --- | --- |
| ![Artwork gallery with Nightshade wallpapers](docs/screenshots/library.webp) | ![Eight coordinated Nightshade scenes](docs/screenshots/sets-multi-monitor.webp) |
| **Synchronised playback** | **Adaptive setup** |
| ![Synchronised Now Displaying with current artwork and upcoming scenes](docs/screenshots/now-displaying-synchronised.webp) | ![Setup wizard with companion scene discovery](docs/screenshots/setup-discover-scenes.webp) |

[Explore the full screenshot gallery](docs/screenshots.md).

## Requirements

KDE Plasma 6, Qt 6, CMake and a C++ compiler. The native QML module provides central library, display and setup functionality. KScreen support is optional at build time and supplies display-priority information. Arch Linux / EndeavourOS is the tested installation target; other distributions may require different package names and Qt import paths.

## Install on Arch / EndeavourOS

> **Development branch — VM testing.** These instructions install the experimental persistent-preview-cache branch, not the stable release. Use a test VM or back up your configuration first.

For a fresh installation on an Arch / EndeavourOS KDE Plasma 6 VM, open a terminal in your home directory and run:

```sh
sudo pacman -S --needed git cmake gcc make pkgconf qt6-base qt6-declarative qt6-svg libkscreen wayland wayland-protocols &&
git clone --branch perf/persistent-preview-cache --single-branch https://github.com/TheArcaneProject/arcane-wallpaper.git &&
cd arcane-wallpaper &&
cmake -S native -B build/native -DARCANE_QML_INSTALL_DIR=/usr/lib/qt6/qml -DARCANE_REQUIRE_WAYLAND_WINDOW_ID=ON &&
cmake --build build/native --parallel 4 &&
sudo cmake --install build/native &&
kbuildsycoca6 &&
kpackagetool6 --type Plasma/Wallpaper --install "$PWD" &&
systemctl --user restart plasma-plasmashell.service
```

For an existing checkout and installation of this test branch, run the following from the repository directory:

```sh
git pull --ff-only &&
sudo pacman -S --needed pkgconf wayland wayland-protocols &&
cmake -S native -B build/native -DARCANE_QML_INSTALL_DIR=/usr/lib/qt6/qml -DARCANE_REQUIRE_WAYLAND_WINDOW_ID=ON &&
cmake --build build/native --parallel 4 &&
sudo cmake --install build/native &&
kbuildsycoca6 &&
kpackagetool6 --type Plasma/Wallpaper --upgrade "$PWD" &&
systemctl --user restart plasma-plasmashell.service
```

Restarting Plasma Shell briefly interrupts the desktop. The Wayland identity build is required here so the taskbar icon fix can be tested without silently falling back to the previous window-icon implementation.

Right-click the desktop, open Plasma's wallpaper configuration and select **Arcane Wallpaper Engine** as the wallpaper type. Click **Apply** to activate Arcane, then use **Open Setup Wizard** or **Open Library** in Plasma’s wallpaper settings. You can also open **Wallpaper Library** from the desktop context menu. The original settings, including Wallhaven and crossfade, remain available under **Advanced wallpaper settings**. Your existing settings are not silently replaced by the wizard.

## Tests

Install Node.js alongside the build dependencies, then run:

```sh
bash scripts/test-all.sh
```

The runner builds isolated native and Qt Quick tests and runs JavaScript regressions without installing the wallpaper or changing live wallpaper configuration. See [testing](docs/testing.md).

The development build at `ee7240e` passed [CI #324](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/50242768669) (19 native/QML targets and JavaScript regressions) and [performance comparison #99](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/50242768486). See the candidate notes for desktop acceptance and remaining checks.

The v1.7.0 implementation passed [CI #120](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/49223540392) (15 native/QML suites and 14 JavaScript test files), followed by seven maintainer-confirmed desktop smoke checks. Not every distribution, Qt style or physical hardware/recovery combination has been tested.

## Privacy and artwork

Local wallpaper management works without a mandatory online account. Wallhaven searches contact Wallhaven when selected. Original artwork is not modified; users supply their own images and retain responsibility for their rights to use them. Review logs and screenshots for personal paths and artwork before attaching them to issues.

## Documentation

- [Next release — candidate notes](docs/release-1.7.1.md)
- [Screenshot gallery](docs/screenshots.md)
- [v1.7.0 release notes](docs/release-1.7.0.md)
- [v1.6.1 release notes](docs/release-1.6.1.md)
- [v1.6.0 release notes](docs/release-1.6.0.md)
- [Central library](docs/central-library.md)
- [Display management](docs/display-manager.md)
- [Setup wizard](docs/setup-wizard.md)
- [Configuration backup and restore](docs/configuration-backup.md)
- [Roadmap](docs/roadmap.md)

## Licence

MIT — see [LICENSE](LICENSE).

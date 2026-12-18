# Arcane Wallpaper Engine — next release (v1.7.1 draft)

A substantial performance, reliability and usability update to v1.7.0 for KDE Plasma 6. This is a candidate document, not a published release. The final version number and promotion are reserved for the maintainer's approval.

![Nightshade Aurora across two displays](screenshots/desktop-aurora.webp)

## What's new

### A more responsive artwork library

- Persistent, size-tiered local previews shared across the Library, Sets, scene editor and playback views. Recently visible tiles can retain their ready artwork during scrolling and zooming.
- Gallery layout, thumbnail loading and selection refinements keep interaction responsive without modifying the original artwork.
- Stable playback previews reuse prepared artwork for current, next and previous scenes. Persistent cache size and memory retention are bounded; cold loads, large collections and decode speed still depend on hardware and source availability.

### A clearer multi-monitor experience

- Coordinated scenes and saved sets, with independent and synchronised playback, custom or filename display order, and separate temporary queue edits.
- Refined artwork-first Library, Sets, Now Displaying, Displays and Sources layouts, with more consistent zoom, clearer display naming, artwork information and contextual controls.
- Synchronised playback previews and queue thumbnails follow detected physical monitor positions rather than internal display IDs.
- Improved workspace branding, desktop context menu integration and Wayland window identity. The KDE wallpaper configuration now offers a simple Library / Setup Wizard gateway, with the previous controls retained under Advanced wallpaper settings.

### More dependable setup and playback

- Optional adaptive setup wizard for one or multiple displays, source folders, companion discovery, scene and set creation, rotation and explicit review. Existing settings are not silently replaced.
- Improved first-playback bootstrap for newly configured local displays, without requiring a legacy wallpaper folder to become ready first.
- Source availability handling distinguishes missing artwork from permanent catalogue changes. Unavailable material is skipped or suspended as appropriate, and restored files or SMB sources can rejoin rotation automatically. If all artwork is unavailable, displays can temporarily be black.
- Persistent catalogue and playback sessions, including previous/next history and existing configuration recovery. Original artwork is never moved or deleted by this update.

### Configuration backup and restore

- Export saved Arcane configuration from Sources, including catalogue, display assignments and playback settings.
- Validated same-machine import, with an automatic recovery archive and restart of Plasma; optional Expert Mode reset.
- Backups do not contain your original images or preview cache, and are not a cross-machine migration tool. Keep exports private: local paths and display identifiers are included.

See [configuration backup and restore](configuration-backup.md), [persistent preview cache](persistent-preview-cache.md) and the [screenshot gallery](screenshots.md).

## Upgrade and compatibility

A native rebuild is required when updating from v1.7.0. Back up the existing Arcane and Plasma configuration before upgrading. The tested target is Arch / EndeavourOS with KDE Plasma 6 and a systemd-managed Plasma user session; other distributions may require different dependencies and Qt paths.

The [README](../README.md) currently documents the development branch installation. Once the maintainer approves promotion, the stable installation and version metadata will be updated for the published release. No stable branch, tag or release is changed by this candidate preparation.

## Validation

The candidate code at `ee7240e` passed [main CI #324](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/50242768669) (all 19 native/QML test targets and JavaScript tests) and [playback performance comparison #99](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/50242768486).

Maintainer-confirmed desktop acceptance during this development cycle:

| Area | Confirmed result |
| --- | --- |
| Display naming | 3/3 passed |
| Missing wallpaper recovery | A missing scene is excluded from rotation until the wallpaper returns |
| SMB disconnect / reconnect | 4/4 passed; artwork temporarily unavailable, then recovered without configuration loss |
| Configuration restoration | 6/6 passed |
| Site C clean installation | 10/10 passed |
| Plasma gateway | 4/4 passed |
| Physical monitor preview ordering | Confirmed on the real desktop; captured in the gallery |

These checks reflect the reported scenarios, not exhaustive validation of all hardware, network conditions, distribution packages, or crash-recovery paths. Performance workflow success is not a measured guarantee of physical display frame pacing.

## Remaining release gate

- Confirm the sequence editor shows readable wallpapers with spaces in filenames without the false availability warning. Its earlier capture has been excluded from the gallery pending this targeted check.
- Verify candidate CI and performance results after the final changes; do not repeat unrelated desktop acceptance unnecessarily.
- Confirm version number, final metadata, installation instructions and release approval.
- Promote to main, verify main CI and publish the tagged release only after the maintainer explicitly authorises those actions.

No release or version bump has been made in this draft.

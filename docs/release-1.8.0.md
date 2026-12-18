# Arcane Wallpaper Engine — v1.8.0

A substantial performance, reliability and usability update to v1.7.0 for KDE Plasma 6.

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

Follow the [README installation and upgrade instructions](../README.md) for the stable branch. The new configuration export is available from Sources; preserve a separate backup of your existing configuration and artwork.

## Validation

The release implementation at `c18d266` passed [main CI #326](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/50245435046) (all 19 native/QML test targets and JavaScript tests) and [playback performance comparison #101](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/50245435053).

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
| Custom display order | 4/4 passed; all eight wallpapers visible, no false availability warning, reordering and saved order verified |

These checks reflect the reported scenarios, not exhaustive validation of all hardware, network conditions, distribution packages, or crash-recovery paths. Performance workflow success is not a measured guarantee of physical display frame pacing.

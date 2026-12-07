# Arcane Wallpaper Engine — v1.5.0

Release consolidation approved on 7 December 2026. Tested implementation: `9c959a8`. This release commit changes package version and documentation only.

## New in v1.5.0

- Folder-backed and hybrid collections, including recursive scanning, manual membership, exclusions and unavailable-folder recovery.
- Bulk companion-set discovery from selected images or an explicitly chosen folder. Preview and explicit approval, ambiguous-candidate review, duplicate-safe batch saves and optional collection membership.
- Refined six-page workspace: expandable Library folder navigation, artwork-first browsing, separate current-display and selection indicators, contextual actions and consolidated view settings.
- Collections browsing separated from editing, with cover previews and existing save/discard protection.
- Searchable wallpaper-set gallery, coordinated previews, responsive display assignment editor and direct activation.
- Centred playback transport, clearer independent/synchronised controls, consistent display cards and Sources summary/ratio distribution.
- Legacy duo enablement retired from normal configuration; existing configurations are preserved with a disable-only recovery path. No automatic migration.
- Unified native, JavaScript and isolated QML regression runner, GitHub Actions and workspace component-loading checks.

## Existing capabilities

Central wallpaper library and registered display management, explicit assignments, independent and synchronised rotation, persistent queues/history, countdown, interactive queue editing and Wallhaven source support. Original artwork is not modified.

## Validation

- User previously reported 99/99 cumulative desktop checks through folder-backed collections.
- User confirmed the bulk companion desktop smoke check before the interface refinement.
- CI [#16](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47916261404) passed on `9c959a8`: 12 C++/QML suites, 9 JavaScript test files, no failures. Includes workspace component-loading regression coverage.
- User accepted the six-page desktop visual review, then confirmed the final smoke checks (Library opening, Displays alignment, shared Refresh and normal wallpaper rotation) on 7 December 2026.
- These are scoped regression and real desktop checks, not exhaustive validation of every Plasma version, physical display disconnect or legacy migration configuration.

## Installation / upgrade on the existing development machine

From the repository root:

```sh
git fetch origin &&
git switch main &&
git pull --ff-only &&
cmake -S native -B build/native -DARCANE_QML_INSTALL_DIR=/usr/lib/qt6/qml &&
cmake --build build/native --parallel 2 &&
sudo cmake --install build/native &&
kpackagetool6 --type Plasma/Wallpaper --upgrade "$PWD" &&
systemctl --user restart plasma-plasmashell.service
```

If the tested native module is already installed, the release-only metadata update does not require a native rebuild. Preserve existing catalogue and Plasma configuration.

## Release scope

Main may be fast-forwarded to this version-only consolidation commit after confirming ancestry and the final diff. Git tag/publication is a separate operation; this document does not claim a published GitHub release. Feature freeze remains in effect for v1.5.0. The next planned milestone is the optional first-run Setup Wizard (v1.6.0).

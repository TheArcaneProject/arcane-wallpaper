# Arcane Wallpaper Engine — proposed v1.5.0 release

Status: release preparation; not published. Installed metadata remains 1.4.1 until release approval.

## Highlights

- Central wallpaper library and unified display, collection, set and playback management.
- Registered displays, explicit monitor assignment and compatible companion sets.
- Independent and synchronised rotation with persistent queues/history, countdown and interactive queue editing.
- Folder-backed and hybrid collections, including recursive scanning and exclusions.
- Bulk companion discovery from selected images or a folder. Explicit approvals, preview and manual review for ambiguous candidates; duplicate-safe batch creation and optional collection membership.
- Unified automated native, JavaScript and isolated QML regression runner and GitHub Actions workflow.

## Changes since current main

Folder-backed collections and their live playback handling, bulk companion review and transactional saving, and automated testing infrastructure. The other highlights above are cumulative project capabilities, not necessarily new relative to main.

## Evidence

CI run [#1](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47901000520) passed at commit 95bc608: 11 native suites, one Qt Quick integration suite and nine JavaScript test files. Later commits through the release preparation stage change documentation only. User previously reported 99/99 cumulative manual checks before the bulk companion stage. The QML test exercises the real dialog and native storage/scanner using isolated fixtures and simulated displays; it does not replace live Plasma integration.

## Final desktop smoke gate

Install the consolidated development branch once (existing development machine; commands from repository root):

```sh
git fetch origin &&
git switch feature/bulk-companion-sets &&
git pull --ff-only &&
cmake -S native -B build/native -DARCANE_QML_INSTALL_DIR=/usr/lib/qt6/qml &&
cmake --build build/native --parallel 2 &&
sudo cmake --install build/native &&
kpackagetool6 --type Plasma/Wallpaper --upgrade "$PWD" &&
systemctl --user restart plasma-plasmashell.service
```

1. Check both live desktops retain their expected wallpapers and existing playback mode; open the Arcane menu and library.
2. Open Sets > Bulk companion sets, select an existing Duo folder with subfolders and discover. Verify the dialog opens, actual monitor labels and previews look correct, and Cancel returns to Sets. No new sets need to be saved for this smoke test.

Report any unexpected behaviour; otherwise record the smoke pass. Do not repeat automated checks manually. This is a limited real-desktop smoke test, not full coverage of physical disconnects or every possible Plasma interaction.

## Release gate

After the smoke check, record the result, update release metadata to the agreed version, verify the final diff, and fast-forward main only if the tested code remains unchanged. No release tag or public release has been created. Workflow dispatch is already configured but requires the workflow to exist on the default branch before the manual Actions UI becomes available. Connector-originated updates have not reliably triggered CI; developer-authenticated push worked. See testing.md.

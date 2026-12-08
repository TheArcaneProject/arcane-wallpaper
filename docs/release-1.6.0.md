# Arcane Wallpaper Engine — v1.6.0

Release candidate prepared 8 December 2026. Verified implementation: `eb559c3`. This candidate updates package metadata and documentation only. The release candidate and main passed CI; publication is pending a public-release audit.

## New in v1.6.0

- Optional, seven-stage Setup Wizard in the central Library, with a first-run invitation, explicit Skip and manual reopening.
- Friendly display discovery, identification, naming and conservative registration; connection-based identity requires explicit consent.
- Draft wallpaper sources with recursive scanning, availability and aspect-ratio summaries.
- Optional companion-set discovery, visual previews and explicit candidate approval based on relationship evidence, not aspect ratio alone.
- Keep current playback, configure independent rotation or synchronise eligible displays using compatible companion sets.
- Review before Apply, guarded single catalogue transaction and explicit live playback results, including partial-failure recovery and safe retry.
- Visited-section sidebar navigation, clearer playback cards, branded welcome and completion pages, keyboard-accessible controls and rotation-state glyph refinement.

## Existing settings and limits

Draft editing and cancellation do not save wallpaper settings. Existing display IDs, assignments, unrelated catalogue fields and saved playback groups are preserved. Apply checks reviewed data and fresh hardware/source conditions; stale reviews must be repeated. Catalogue save and live playback are separate operations, not a distributed atomic transaction. A partial failure may leave successful catalogue changes saved; the wizard reports the outcome and supports safe recovery. Skip and successful Finish record the onboarding decision. Collection-specific playback selection is not part of this milestone; remote, legacy-linked and already-grouped displays are not reconfigured through the wizard.

## Validation

- [CI #43](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47958779286): 13/13 CTest suites (native and isolated Qt Quick), all configured JavaScript tests passed.
- On 8 December 2026 the user accepted the updated wizard on their existing dual-display KDE Plasma installation and confirmed that Apply works. Exact changed fields were not recorded; this is a scoped desktop acceptance, not exhaustive hardware or clean-install validation.
- Release-candidate CI #44, the user-reported local regression suite and [main CI #45](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47961120556) passed at `d80b5aa`. Physical hotplug, every playback mode and recovery permutation, fresh-install onboarding and alternate Qt styles have not all been independently validated.

## Upgrade

Back up existing Arcane and Plasma configuration before upgrading. From the repository root on EndeavourOS/Arch (after the release has been merged to main):

```sh
git fetch origin &&
git switch main &&
git pull --ff-only &&
cmake -S native -B build/native -DARCANE_QML_INSTALL_DIR=/usr/lib/qt6/qml &&
cmake --build build/native --parallel 4 &&
sudo cmake --install build/native &&
kpackagetool6 --type Plasma/Wallpaper --upgrade "$PWD" &&
systemctl --user restart plasma-plasmashell.service
```

The native module must be upgraded alongside the wallpaper when coming from v1.5.0. If the tested v1.6.0 native module is already installed, the release-only metadata update does not require rebuilding it. See [native installation instructions](../native/README.md) and [testing](testing.md).

## Release scope

No new features after the verified implementation. Keep existing user artwork and settings intact. The release tag and GitHub release are separate publication operations after main validation.

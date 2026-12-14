# Arcane Wallpaper Engine — v1.7.0

A major workspace, playback and onboarding update for KDE Plasma 6, prepared 14 December 2026.

## What's new

- Saved set ordering: shuffle, natural filename order and custom sequences for individual wallpapers and coordinated scenes. Edit the full saved sequence in the Sets workspace; temporary queue edits remain distinct from permanent ordering.
- Independent and synchronised sequential playback, with persistent sessions, history, repeat cycles and explicit set switching.
- Unified Sets workspace with single- and multi-monitor views, proportional display arrangements, scene previews, linked folders and inline editing.
- Artwork-first Library, integrated original-image preview with zoom/pan, improved filters and collapsible sidebars.
- Redesigned Now Displaying, Displays and Sources pages, with actual playback timing, editable clock intervals, queue controls and clearer display identification.
- Shared Arcane appearance controls: custom accent, system palette or optional Arcane Core integration, plus independently adjustable surface brightness and accent intensity.
- Seven-stage setup wizard with separate scene discovery and scene/set creation, linked-folder drafts, explicit per-rotation set and interval selection, and an isolated desktop playback demonstration. Successful Apply returns to the Library; incomplete operations retain recovery controls.

## Upgrade and compatibility

Back up existing Arcane and Plasma configuration before upgrading. Existing artwork is not modified. Existing shuffle preferences remain the default for records without an explicit sequence mode. The native module must be rebuilt for this release.

From an existing checkout after the release is promoted to main:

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

The final command briefly interrupts Plasma. For fresh installation and other requirements, see the [README](../README.md).

## Validation

The implementation at `28435dc` passed [CI #120](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/49223540392): 15/15 native and QML CTest suites and 14/14 JavaScript test files. The maintainer subsequently reported all seven final desktop smoke checks passing on their existing Plasma installation: retained wallpapers/settings, independent rotation, synchronised rotation and direct set switching, playback/queue controls, Review demonstration, successful Apply returning to Library, and state restoration after Plasma restart.

These checks do not establish compatibility with every distribution, Qt style, display topology or failure/recovery combination. The demonstration uses a sample order and may omit artwork unavailable to its preview; it does not change live playback. Mixed independent and synchronised rotation choices in setup do not imply a new arbitrary mixed-session scheduler. Animated wallpapers, advanced rendering and standalone manager/taskbar identity work remain deferred.

Release-candidate and main CI verification are separate from the implementation evidence above.

# Arcane Wallpaper Engine — v1.7.1 (draft)

A usability and artwork-first refinement of v1.7.0. This document is a release candidate draft; the public version remains 1.7.0 until final acceptance and promotion.

## What's new

- A cleaner Library with a compact footer, visible gallery zoom, Ctrl+scroll zoom, selection shortcuts, source navigation and contextual companion actions instead of a persistent companion strip.
- Consistent thumbnail zoom across Library, Sets and sequence views, with bounded thumbnail decoding and caching.
- Sets opens an available saved set without starting playback. The library artwork picker supports adding to existing sets, discovering missing companions and using folders as live sources.
- Clearer editing controls: clean editors offer Close; changed editors offer Cancel and Save, with Save and Play available for inactive sets. Monitor membership is shown alongside the corresponding display columns.
- Now Displaying has an independent/synchronised view switch, contextual playback controls, immediate interval presets and debounced custom interval edits.
- More compact Displays and Sources workspaces, clearer labels and a shared settings control. Optional Expert controls reveal specialist scene management, statistics and desktop preview functions.
- Improved setup wizard playback diagrams and added native, JavaScript and Qt Quick regression coverage.

## Upgrade

An upgrade from the public v1.7.0 requires rebuilding the native module: this branch adds catalogue support for arrangement renaming and persistent expert preferences. Back up Arcane and Plasma configuration before upgrading. Original artwork is not modified.

For the Arch / EndeavourOS installation and build instructions, see the [README](../README.md). Once the release has been promoted, use the main branch and the upgrade procedure described in the [v1.7.0 notes](release-1.7.0.md). A development installation which already has the updated native module only needs a wallpaper package upgrade for subsequent QML-only changes.

## Validation and release gate

The implementation at `c1a560b` passed [automated tests](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/49459935949). The maintainer confirmed the compact Library and removal of the companion strip on their desktop. Full final desktop acceptance is not yet recorded.

Before promoting:

- [ ] Library: ordinary scrolling, Ctrl+scroll and slider zoom, selection shortcuts, contextual actions, footer at normal and minimum window sizes.
- [ ] Sets: initial selection does not start playback; create/edit/save/cancel, companion picker and folder-backed membership; verify both single-monitor and synchronised editing.
- [ ] Now Displaying: changing view does not change playback; preset/custom interval, active set switching, saved order and queue controls behave as expected.
- [ ] Displays and Sources: display layout, source scanning, pending changes, save/discard and accessible settings on each workspace.
- [ ] Expert preferences persist across restart; existing sets, assignments and playback resume correctly. Verify wizard demonstration and Apply with a safe test configuration or explicitly record any untested path.
- [ ] Capture final screenshots (Library, Sets, multi-monitor set editor, Now Displaying, Displays, Sources); confirm artwork and personal paths are suitable for publication.
- [ ] Update metadata, changelog, README and release notes; verify candidate CI, merge to main, verify main CI and publish the release only after owner approval.

Do not treat passing automation as confirmation of untested desktop interactions or distribution compatibility. No public release or version bump has been made in this draft.

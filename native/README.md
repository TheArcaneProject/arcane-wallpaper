# Arcane Wallpaper native context menu (experimental)

This optional Qt 6 QML plugin supplies the QWidget-based QMenu required by Plasma's QAction desktop context menu. It groups the existing wallpaper actions under one native **Arcane Wallpaper** submenu without patching Plasma. Existing actions are reused, including their enabled states, labels and callbacks. If the plugin is absent or cannot be loaded, the wallpaper uses its existing flat menu.

## Build and test (Arch / EndeavourOS)

From the repository root:

```sh
sudo pacman -S --needed cmake gcc make qt6-base qt6-declarative
cmake -S native -B build/native -DARCANE_QML_INSTALL_DIR=/usr/lib/qt6/qml
cmake --build build/native
ctest --test-dir build/native --output-on-failure
sudo cmake --install build/native
kpackagetool6 --type Plasma/Wallpaper --upgrade "$PWD"
systemctl --user restart plasma-plasmashell.service
```

The install step puts only the optional Arcane QML module in Qt's system import directory; the wallpaper package is still installed per user. Do not merge until the menu has been checked on a running Plasma desktop.

## Desktop acceptance checks

- Right-click each desktop: exactly one Arcane Wallpaper entry, with a native arrow.
- Hover over it: nine existing actions are available in three groups (playback, current image, library/statistics), with Next above Previous.
- Check Next from image A moves to image B, Previous returns to A, and Next returns to B. Check pause/resume, favourites, library, statistics, reshuffle and opening the image/folder.
- Verify disabled actions remain disabled and pause/favourite labels update.
- Verify independent monitor state remains unchanged.
- Verify the original flat menu remains available if the native module is removed and Plasma restarted.

No rotation, statistics, wallpaper data or monitor-pairing logic is changed by this branch.

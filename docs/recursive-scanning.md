# Recursive local wallpaper scanning

Enable **Include subfolders** in the local wallpaper settings. The existing monitor tag continues to filter the complete catalogue by filename. Leave the checkbox unchecked to retain the previous single-folder behaviour. Wallhaven is unchanged.

The updated optional native QML module must be built and installed for recursion. If the scanner is missing or the selected root is inaccessible, the engine stops recursive rotation and shows the error in the library instead of silently selecting an incorrect wallpaper. The scanner skips hidden files, symbolic links, unreadable files and unsupported filename extensions. It scans on configuration changes and every 30 seconds; scans are synchronous and intended for modest local libraries, not huge or slow network directories.

Build and test from the repository root:

```sh
cmake -S native -B build/native -DARCANE_QML_INSTALL_DIR=/usr/lib/qt6/qml
cmake --build build/native
ctest --test-dir build/native --output-on-failure
node tests/monitor-tags.test.js
```

Install only after passing tests:

```sh
sudo cmake --install build/native
kpackagetool6 --type Plasma/Wallpaper --upgrade "$PWD"
systemctl --user restart plasma-plasmashell.service
```

Desktop checks: select the same root on both desktops, enable subfolders and assign their respective tags. Confirm nested images appear in each library, mismatched tags do not, and newly created/renamed/deleted images are reflected within approximately 30 seconds. Disable recursion to verify the old single-folder catalogue. Confirm favourites and history continue to work. Paired selection and synchronisation are not implemented yet.

## Empty folder configuration

With Local folder selected, clear the folder field: the settings show a warning, and applying the empty setting shows a non-interactive desktop notice instead of an unexplained black desktop. Rotation is disabled until a folder is chosen. Select a valid folder and apply: the notice disappears and scanning resumes. Confirm Wallhaven never shows the missing-folder warning. These checks apply whether recursion is enabled or disabled.

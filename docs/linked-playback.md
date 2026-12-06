# Experimental linked duo playback

Enable Synchronise paired wallpapers on both local-folder desktops. Both need the same source root and reciprocal monitor/companion tags. Include subfolders when using Duo collections. The 21x9 desktop supplies the interval, or the alphabetically first tag for custom tags.

The optional native module coordinates the two instances in the same plasmashell process. It intersects their eligible pair IDs, so excluding either member removes that pair from shared rotation. Next, Previous, Display now, Pause/Resume, Reshuffle and the automatic timer act on the shared group. There is one timer, not two. Unmatched images remain visible in the library but cannot be selected in linked mode. Disable linking to use independent rotation. If a peer is absent or duplicated, rotation waits; existing displayed images are retained until a complete group is available. If a complete group has no eligible pairs, both display no image. Current pair is restored from the leader's saved image when possible after restart, but shared queue/history are session-only. Statistics and favourites remain per monitor; manual skips are recorded on the invoking desktop. Asynchronous image decoding may cause small differences in visible crossfade start time. Mixed solo/duo scheduling and cross-process / Arcane Core integration are future work.

Build and test:
```sh
cmake -S native -B build/native -DARCANE_QML_INSTALL_DIR=/usr/lib/qt6/qml
cmake --build build/native
ctest --test-dir build/native --output-on-failure
node tests/monitor-tags.test.js
node tests/wallpaper-pairs.test.js
```

Desktop acceptance: install the native module and wallpaper, restart Plasma, enable linking on both monitors. Use the Test folder with three complete pairs; verify active status, Next on either monitor, Previous, Display now, pause/resume, automatic rotation (1 minute on main), exclusion on either monitor, disabling linking, and restart. Use visibly distinct pair labels so matching can be confirmed. Verify independent mode remains unchanged. Do not merge until desktop testing passes.

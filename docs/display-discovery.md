# Physical display discovery

Experimental context menu: Arcane Wallpaper → Display Discovery. This queries Qt's live QScreen list from inside plasmashell, showing connector, manufacturer, model, available serial, logical geometry, scaling and primary status. Display numbers are session-only. Pixel estimates are not authoritative physical modes under fractional scaling.

Remember display explicitly registers a new screen with a unique usable hardware fingerprint in the persistent catalogue. Matching uses a hash of manufacturer, model and serial, not resolution, numbering or position. Serial-less or duplicate fingerprints are not automatically assigned, and connector matches alone are only candidates for manual confirmation. A replaced screen on the same port is not silently bound to an old registration. Some firmware reports misleading non-placeholder serials; hardware identity is best effort, not proof. Manual identification/connector binding and physical-screen overlays are planned for the manager.

Saved registrations remain in JSON when monitors disappear. The screen list refreshes on screen add/remove, primary and geometry signals; the Refresh button also rereads the catalogue. Multiple open windows may have stale registration snapshots until refreshed; writes are protected by the existing catalogue lock. No automatic writes on hotplug.

This stage does not change wallpaper assignments or linked playback. Existing duo mode still waits for a missing instance. Future group engine default is continue rotating with offline members retained, then restore the current set on reconnect, with configurable alternatives.

Desktop test: build, run CTest, install native module and package, restart Plasma. Open Display Discovery, note both connectors and serial availability. Remember uniquely identified displays, turn off one monitor, check live and saved lists, then turn it back on. If the OS keeps reporting the screen as connected, Arcane cannot infer that its panel is powered off. Restart Plasma and check saved IDs are recognised. No need to change wallpaper configuration. Do not register an ambiguous screen until the manual identification UI is available.


## Manual identification and registration

Click the display name (or Identify inside the registration dialog) to request a non-activating fullscreen label on that output for approximately 2.2 seconds. Qt/Wayland fullscreen output selection is used; final placement depends on the compositor and requires a live test.

Remember display opens a name and registration dialog. For a unique serial, the serial identity is saved; otherwise, with explicit confirmation, a connector+manufacturer+model hash is saved. A model and unique connector are required. The latter is a port binding, not proof of the physical panel's identity. Identical serial-less panels swapped between ports cannot be distinguished. A different reported model at a known connector will not automatically inherit its registration. If both serial and port match different records, the result is ambiguous. Select an offline/ambiguous registration to rebind it explicitly, retaining its UUID and assignments. Rename preserves identity. No display is deleted on disconnect.

Existing version-1 catalogues remain readable; optional manufacturer, model and portKey fields are added on explicit save. Registration changes do not alter playback yet. Test clicking each display name on Wayland, remembering both serial-less monitors, restarting Plasma, powering off each display and reconnecting. Verify saved display count and names stay stable.

## KDE numbering and priority

Qt enumeration and primaryScreen can disagree with KDE on Wayland. When KF6Screen is present at build time, query KScreen asynchronously, monitor configuration changes, and join enabled connected outputs to live Qt screens by unique connector. Display number uses KScreen output ID, primary uses priority 1, and UUID is displayed for diagnostics when the installed API supports it. Qt is still used for geometry, model/serial and overlays. If KScreen is missing or fails, keep temporary Qt numbering and explicitly show primary/priority unknown instead of claiming Qt's primary designation is authoritative. No output UUID is used as a persistent identity and no KDE settings are changed. On Arch, the libkscreen package provides KF6Screen. Re-run CMake and look for the KScreen support enabled message. Test against kscreen-doctor -o and after primary changes or hotplug.

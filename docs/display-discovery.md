# Physical display discovery

Experimental context menu: Arcane Wallpaper → Display Discovery. This queries Qt's live QScreen list from inside plasmashell, showing connector, manufacturer, model, available serial, logical geometry, scaling and primary status. Display numbers are session-only. Pixel estimates are not authoritative physical modes under fractional scaling.

Remember display explicitly registers a new screen with a unique usable hardware fingerprint in the persistent catalogue. Matching uses a hash of manufacturer, model and serial, not resolution, numbering or position. Serial-less or duplicate fingerprints are not automatically assigned, and connector matches alone are only candidates for manual confirmation. A replaced screen on the same port is not silently bound to an old registration. Some firmware reports misleading non-placeholder serials; hardware identity is best effort, not proof. Manual identification/connector binding and physical-screen overlays are planned for the manager.

Saved registrations remain in JSON when monitors disappear. The screen list refreshes on screen add/remove, primary and geometry signals; the Refresh button also rereads the catalogue. Multiple open windows may have stale registration snapshots until refreshed; writes are protected by the existing catalogue lock. No automatic writes on hotplug.

This stage does not change wallpaper assignments or linked playback. Existing duo mode still waits for a missing instance. Future group engine default is continue rotating with offline members retained, then restore the current set on reconnect, with configurable alternatives.

Desktop test: build, run CTest, install native module and package, restart Plasma. Open Display Discovery, note both connectors and serial availability. Remember uniquely identified displays, turn off one monitor, check live and saved lists, then turn it back on. If the OS keeps reporting the screen as connected, Arcane cannot infer that its panel is powered off. Restart Plasma and check saved IDs are recognised. No need to change wallpaper configuration. Do not register an ambiguous screen until the manual identification UI is available.

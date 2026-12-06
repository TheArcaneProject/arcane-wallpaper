# Central Display Manager (stage 1)

Open Arcane Wallpaper → Display Manager from either desktop. Existing display registrations and identification are retained. Each active wallpaper item registers its actual QQuickWindow screen and live settings with a process-wide native registry. Only unique live instances on recognised displays are editable; duplicate instances, unknown displays, offline displays and Wallhaven are not editable. Screen connector plus current hardware/port fingerprint is checked again before dispatch. No KDE display configuration is changed.

For a local display, disable linked mode before editing its folder, tags, recursive scan and interval. Settings are written to the existing Plasma wallpaper configuration, not duplicated in the catalogue. Select both registered displays, then Enable duo; both must use the same existing local folder, same scan mode and reciprocal distinct tags. A third active linked instance with the same group key is rejected. Disable duo acts on selected displays; select both to return them to independent playback. A single selected display can be unlinked, leaving its peer waiting until unlinked or rejoined. Commands are dispatched to live instances in one event turn; the library's linked status confirms actual readiness after scanning. The manager shows a request acknowledgement, not a guarantee of playback or disk persistence.

Stage 1 does not support offline edits, persistent group profiles, arbitrary-size linked playback, manual image assignments or mixed rotation. Existing disconnect behaviour is unchanged. These follow in later stages. Existing names, assignments and other wallpaper settings are preserved. This is not a replacement for KDE's display configuration.

Build/test with CMake and CTest (six tests). Desktop acceptance:
1. Open manager from both screens and verify each registered display reports its own live tag and folder. If no unique active wallpaper instance is shown, stop and diagnose screen routing.
2. Select both, Disable duo, verify both settings and independent playback.
3. Edit interval on one monitor from the other; verify only the intended instance changes and settings persist on restart.
4. Select both and Enable duo; verify matching wallpapers and linked next/previous from either screen. Try incompatible tags/folders; request should be rejected without changing either display.
5. Disconnect DP and verify its registration remains offline, without allowing edits to the wrong desktop; reconnect and verify the live endpoint returns. Check restart persistence.

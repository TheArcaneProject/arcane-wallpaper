# Workspace refinement — December 2026

## Design principles
- The active Arcane palette supplies colour; the diamond-shaped seek handle is the shared visual identity, suitable for future Arcane Resonance components.
- Keep primary controls visible, secondary actions in context menus or More. Never delete an underlying capability merely because its duplicate control is removed.
- Preview aspect ratios and cache identities remain independent of workspace geometry.

## Library and Sources
Enabled local source folders contribute to one catalogue. Selecting a source navigates to its folder root in Browse by Folder; other source roots remain visible. All Wallpapers selects the entire filtered catalogue. The separate source filter is removed. Assignment actions remain in context/More; local Display on remains in context. Remote Display now is retained. Open Containing Folder selects the image with Dolphin, with a folder-opening fallback.

## Sets
New Set sits in the sidebar; a header fallback remains when the sidebar is collapsed. Read-only preview size fits the viewport where possible, with minimum tile size and scrolling for large sets. The edit view retains continuous slider/wheel zoom. Live folder linking is in set actions. Play On and Delete remain in the set context menu.

## Now Displaying
Default queue width is approximately 27% on large windows, with a practical minimum. The queue is resizable and collapsible and its preference is saved independently of the Library/Sets sidebars. Display previews use reported screen proportions. The interval editor retains independent spin fields, editable values, wheel adjustment and presets inside a compact shared design. Playback order is compact and icon-led; transport uses conventional Play/Pause. Queue actions are icon-only and row actions remain available through right-click.

The seek bar changes the current countdown only, not the stored rotation interval, queue or history. Both local independent and synchronised playback timers support it. Explicit seeking while paused records a transient remaining time without starting playback; resuming uses that time. New artwork receives the configured interval. Stale artwork/target requests are rejected. A seek is transient, not a persisted session setting; restart retains existing session restoration behaviour.

## Displays
The normal-sized centred layout is retained. The width and preview height expand on larger windows while maintaining the monitor arrangement and leaving space for details.

## Acceptance
CI must pass the native timer/runtime and QML workspace tests, plus performance regression checks. Desktop acceptance remains necessary for layout at maximised ultrawide and small window sizes, real click/drag seek, paused seek, source navigation and Dolphin file selection.

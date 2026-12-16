# Adaptive Setup Wizard

Single-monitor setup uses five visible steps: Welcome, Displays, Sources, Wallpaper & Rotation, Review. The existing internal page IDs and guarded catalogue transaction, explicit playback handoff/review and recovery remain unchanged. No scene or synchronisation controls are needed on the single-monitor route.

The user can keep the current settings, use all wallpapers or create a named selection. Sequential order is implemented by an ordinary filename-ordered set; all-wallpaper sequential sets link the chosen enabled library folders. Existing bound collections are not overwritten. The review is concise, with a collapsible desktop preview only when artwork is available.

Multi-monitor setup retains scene discovery and manual editing. The wallpaper-style choice explains independent and matching wallpaper playback and lets independent users bypass scene editing.

Acceptance: fresh one-monitor VM, no wizard completion flag, add source, choose all/selected wallpapers, choose interval and order, review, apply, verify actual rotation and persisted settings. Repeat with two eligible displays; verify matching and independent paths, backwards navigation, cancellation, recovery, and no hidden changes.

The route is chosen when leaving Sources and stays stable while a draft is in progress, so unplugging a screen cannot silently hide or discard drafted choices. A newly registered display may require a final confirmation of live endpoint settings before rotation starts. The single-monitor finish screen prepares that confirmation when the display is available, without applying unreviewed settings automatically.

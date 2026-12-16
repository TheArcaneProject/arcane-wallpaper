# Adaptive Setup Wizard

Single-monitor setup uses five visible steps: Welcome, Displays, Sources, Wallpaper & Rotation, Review. The existing internal page IDs and guarded catalogue transaction, explicit playback handoff/review and recovery remain unchanged. No scene or synchronisation controls are needed on the single-monitor route.

The user can keep the current settings, use all wallpapers or create a named selection. Both shuffle and sequential all-wallpaper choices create an ordinary folder-linked set. Sequential order uses filename ordering. Existing bound collections are not overwritten. The review is concise, with a collapsible desktop preview only when artwork is available.

Multi-monitor setup retains scene discovery and manual editing. The wallpaper-style choice explains independent and matching wallpaper playback and lets independent users bypass scene editing.

Acceptance: fresh one-monitor VM, no wizard completion flag, add source, choose all/selected wallpapers, choose interval and order, review, apply, verify actual rotation and persisted settings. Repeat with two eligible displays; verify matching and independent paths, backwards navigation, cancellation, recovery, and no hidden changes.

The route is chosen when leaving Sources and stays stable while a draft is in progress, so unplugging a screen cannot silently hide or discard drafted choices. A newly registered display may require a final confirmation of live endpoint settings before rotation starts. The single-monitor finish screen prepares that confirmation when the display is available, without applying unreviewed settings automatically.

## Fresh playback bootstrap
The central source catalogue does not establish a legacy per-monitor folder rotation. An explicit reviewed independent set supplies the new rotation source even if the old source is unready. Endpoint identity, local/independent mode, optimistic catalogue checks, baseline confirmation and native binding validation still apply. The new-display check stops after a bounded number of attempts, shows the reason for any blockage, and can be retried; it no longer requires a working previous rotation to prepare the Start rotation action.

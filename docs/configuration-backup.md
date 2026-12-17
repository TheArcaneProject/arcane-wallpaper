# Configuration backup and restore

Use the two icon-only controls at the bottom-left of Sources. Save or discard
unsaved drafts before exporting or importing. Export Configuration creates a
local `.arcane-backup.json` archive of saved engine settings: the versioned
catalogue, synchronised playback sessions, and Arcane wallpaper-specific Plasma
containment configuration (including independent playback and history).
Original image files, other Plasma configuration and preview caches are excluded.

Import Configuration validates the archive and shows a summary. It replaces,
rather than merges, saved Arcane settings. Import is currently a same-machine,
same-Plasma-containment operation; it deliberately rejects different hardware
identities or wallpaper containment layouts. Keep the original artwork at its
existing paths. This is not a migration tool.

Confirm Restore and restart Plasma. The installed user-level restore helper
stops `plasma-plasmashell.service`, saves a recovery archive under
`$XDG_CONFIG_HOME/arcane/backups/` (normally `~/.config/arcane/backups/`),
applies only the Arcane configuration, rolls back on write failure, and
restarts Plasma. Sources displays the result and recovery archive path on
reopening. The helper is launched with systemd-run --user so it is not killed
with plasmashell. The import requires a systemd-managed Plasma session and the
native helper installed by CMake. No sudo is used for restoration.

A loss of power during a multi-file restore is not a single-filesystem
transaction; retain the external export and the recovery archive. The helper
does not remove backups automatically. Backups include local filenames,
display identifiers and preferences: store them privately.

### Expert Mode reset

Sources exposes Reset Arcane Configuration beside Export and Import only in Expert Mode, with no unsaved drafts. Confirmation uses the offline restoration helper to remove only Arcane wallpaper groups, the catalogue and playback session; it leaves the active Plasma containments, artwork, preview cache and other Plasma settings intact. A `before-reset-*.arcane-backup.json` recovery archive is captured after Plasma stops and can be restored using Import Configuration. Reset is not performed if validation, backup or lock acquisition fails. As with import, individual writes use QSaveFile and rollback, not a multi-file crash-atomic transaction.

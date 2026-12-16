# Unified Sets workspace redesign — v1.7 development

## Goal
Select artwork, arrange it across monitors, press Play. The application handles the existing catalogue/companion relationship internally.

## Agreed direction
- One visible Sets tab, Single Monitor and Multi-Monitor categories. New set is the consistent creation action; Playback order: Shuffle, Custom order, Name order (A–Z). Avoid exposing collections or pairing terminology as separate management concepts.
- Multi-Monitor editor: one column per registered participating monitor, numbered playback rows, drag images between cells and drag rows to reorder. Add/remove monitor columns explicitly; incomplete rows flagged and excluded from playback. Preserve existing selection, thumbnail sizing, explicit save/discard, and original files.
- Visual monitor layout above rows, detected from KDE with manual wallpaper-only placement, orientation, relative geometry, and offline identities. Never change the actual KDE display configuration as a side effect.
- Duplicate the same image independently or span one continuous image across chosen monitors; distinguish these behaviours explicitly. Spanning requires physical layout/rendering work, including mixed resolutions/scaling and offsets. Duplicate assignment needs separate review of catalogue validation.
- Library multi-selection can begin a set or synchronised playback; review suggestions using actual saved relationships and filename evidence, not aspect alone. Allow manual placement and review.
- Right-click set actions Play/Edit/Rename/Delete, explicit confirmation and existing active-binding protection.
- Fill (legacy), Fit, Centre, blurred background as separate renderer work.
- Preserve independent and synchronised rotations, history, temporary queue edits/undo, restart/pause, current source switching, folder sources, registered IDs, and existing catalogue records. No destructive migration.

## First increment
One visible Sets workspace routes the existing editors without changing internal page IDs or catalogue formats. Saved collections filtered by contents; mixed records visible in both categories; empty records visible in both. Existing saved monitor-row editor remains accessible as a transitional tool, not a second main tab. Right-click menu actions operate on the clicked set; deletion uses an optimistic record snapshot and native safeguards. Rename enters the existing editor. No new playback capabilities or renderer changes yet. The full matrix editor will replace the transitional workflow in subsequent increments, after safe atomic row editing is designed.

## Release gate
CI #63/#64 passed for synchronised playback and switching, but desktop acceptance has not been submitted. Do not mark it accepted. Verify unified navigation and existing records, then complete combined synchronised and regression tests before release. Main stays unchanged.

## Matrix transaction foundation
The native saveMonitorMatrix endpoint saves row records, collection membership and order in one locked catalogue transaction. It checks the collection and original row snapshots, retains row IDs, preserves independent images/folders and never deletes detached global monitor rows. Shared rows cannot be edited in place; the editor must offer explicit creation of a separate row. Unchanged legacy rows with different membership or unavailable artwork remain valid and are filtered by existing runtime eligibility. New/edited rows require complete selected columns and distinct readable files; incomplete new rows remain draft-only for this increment (no new persisted incomplete-row schema). An active arrangement bound to this set cannot lose its last complete readable row. No editor, runtime or renderer changes in this foundation. CI must pass before connecting the visual editor.

## Folder review and desktop checks

- In Multi-Monitor, Add folder starts a new set named after the folder. The scan includes subfolders and is a one-time import. Check that existing saved mappings are reused, fresh tagged pairs are selected and ambiguous files are skipped. Discard should leave the catalogue and playback untouched.
- Verify each monitor heading against its artwork. Click a draft cell to choose a file, drag to swap, or drag the row handle for custom order. Expand unmatched images and drag a thumbnail into a draft cell to place it manually. Use Edit copy for a saved row. Check that changing a copy leaves other sets untouched. Advanced exposes monitor selection, order, interval and thumbnail size.
- Save writes the reviewed rows together. Play saves first, then starts playback or switches the matching active arrangement at its existing interval unless edited. If playback fails, the saved set remains available. Verify pause, previous/next, switching, restart and independent display isolation on Plasma.
- Edit rows reopens the grid. Check that mixed records keep independent sources and rows for other monitor layouts. Uncheck a saved row only to detach it. Original files and global rows remain intact.

## Review refinement
The matrix starts at a larger thumbnail height and presents complete-scene,
unmatched-artwork and display counts together. Unmatched artwork is expanded
by default and remains manually assignable; adding artwork can complete
previously unmatched selections. Initial monitor columns favour the layout
with the greatest number of complete scenes, with an active arrangement as
a tie-breaker. The explicit Duo/Set folder convention tolerates untagged
extras only when the remaining tagged images have unique monitor tags and
there is no competing stem group; duplicate tags remain review-only. The
native linked-folder detector follows the same fallback. A pure saved scene
set derives its gallery content from membership rather than a hidden tab,
and its sidebar category opens after saving. Existing records, playback
and preview cache behaviour are unchanged. Real desktop confirmation of the
reported 102-to-48 selection discrepancy is still needed; the precise source
of that earlier discrepancy is not established by these changes.

Library entry-point correction: Create Multi-Monitor set is available in both
normal and expert mode, in the context menu and More actions. Both route the
entire selection to the unified set review. Expert Discover scenes remains a
separate operation that opens the saved-scenes bulk editor; it no longer
replaces the set-creation action.

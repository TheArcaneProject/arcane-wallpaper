# Library and Sets workflow recovery

Branch fix/v1.7.1-library-workflow starts from the tested recovery revision
54cbd7e. Keep the recovery branch, usability branch and main unchanged.

Phase 1: recursive folder selection; separate expand/collapse; recursive counts;
display-only filtering from central catalogue using explicit assignments and
existing filename tag fallback; prune selections excluded by the display filter
without breaking intentional cross-folder selection; desktop rubber-band selection.

Phase 2: reuse Library for set selection, preserve draft and cancellation.
Phase 3: proportional scene matrix, useful zoom and compact row controls.
Phase 4: functional, performance and desktop acceptance. Retain the small-set
rollover observation; no further playback modifications in this batch.

Design choices: display filter does not mutate assignments or rotation; hidden
selections across ordinary folder/search filters remain intentional. Rubber band
selects intersecting visible tiles, including Ctrl additive and reverse drags;
edge autoscroll is not implemented in this initial pass.

Phase 2 initial integration: new set creation from the embedded Sets workspace
uses the existing Library, with additive click/shift selection, Select all shown,
Clear, Cancel, Review/Create, and recursive live-folder linking. Save and restore
ordinary Library selection and display filter. Keep the standalone picker as a
fallback and keep existing suggested-additions/edit picker intact for now;
review-to-Library navigation with preserved manual pairing remains to be designed.

Phase 3 initial geometry: centre review header and list at a common zoom-driven
width, size monitor columns proportional to aspect, cap by available workspace,
scale row height along with width, preserve drag/drop and all row controls.
Increase zoom range to 640 and use larger decode bounds for the larger preview;
this needs real desktop performance and visual validation. No playback changes.

Initial phase 1 CI caught Ctrl modifier loss during mouse drag (ordinary drag,
click and geometry checks passed before that assertion). Use separate explicit
modifier handlers rather than infer modifier state after the grab. Retain the
existing matrix decode bounds for zoom <=280, larger bounds only above that.
Add a functional shared-Library creation dispatch and completion check.

Follow-up: fix the Ctrl-drag test callback's property shadowing (explicit host
qualification). Route embedded single-set additions and matrix companion additions
through the same Library. Preserve suggested-only filtering and included/missing
badges, retain the live matrix loader and edit state during selection, and return
without mutation on cancel. Existing standalone fallback stays intact. The
review-to-Library path adds artwork to the existing draft rather than rebuilding
it, so manual pairings and ordering are retained. Test dispatch and single draft
addition; actual matrix round-trip and visual acceptance still require validation.

Functional CI for edfe746 passed all configured tests (run 49602154449).
Next gate: enable the existing performance workflow on this branch and compare
HEAD directly with the protected 54cbd7e recovery revision on the same worker.
Add a real MonitorMatrix draft test for zoom width, preservation of manual
edits and monitor columns across hide/show, and appending a second pair via
shared selection. This tests the editor lifecycle, not a full interactive
LibraryWindow round trip or physical desktop rendering. No production changes
in this verification commit.

Verification f007fdd: performance run 49636049382 passed. Medians (recovery ->
workflow): cold previews 70 -> 69 ms, forward 3 -> 3 ms, tab return 1 -> 1 ms,
first Sets tile 1131 -> 1127 ms, Sets to playback 85 -> 86 ms, peak playback RSS
126352 -> 124764 KiB. No measured regression in these synthetic workloads;
physical desktop and large matrix rendering are not covered.
Functional run 49636049476 failed only at the new zoom assertion. The gallery
fixture supplies hardcoded display IDs, but the earlier bulk integration test
persists the same artwork with real generated display IDs; folderRows reuses
those saved mappings. Consequently the gallery fixture is not a valid monitor
layout for this test. Move the round-trip test into BulkCompanionIntegration,
where matching registered display IDs are available. Assert two actual columns,
nonzero workspace width, zoom growth, suggested/included context dispatch,
retention of a manually edited scene and successful addition. No production
changes; both previously passing drag and shared single-set tests remain.

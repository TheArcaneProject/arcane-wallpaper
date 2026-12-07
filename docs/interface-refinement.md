# Interface refinement before v1.5.0

Approved design direction: artwork first; browsing before editing; preserve tested engine and catalogue behaviour. User confirmed the final bulk companion desktop smoke check passed on 7 December 2026, then requested a pre-release UI review. Release held until interface refinements are validated.

## Planned stages

1. Playback: centred consistent media transport, explicit independent/synchronised explanations, interval controls grouped separately, preserve queue and countdown. Library: separate active display status from selection. First implementation includes reusable presentation components and focused Qt Quick tests.
2. Library: consolidate view controls; hierarchical folder navigation without changing filtering semantics; contextual actions; optional statistics; retain keyboard and multi-selection behaviour.
3. Collections: browsing-first, visual sidebar, explicit editing transaction; remember last valid selection; preserve manual/derived/hybrid members.
4. Sets: visual gallery, display-aspect previews, editor with save/discard, retain bulk discovery and manual review routing; keep compatibility with standalone windows.
5. Displays: remove legacy enablement from normal interface only after a safe exit/migration path exists; retain ability to disable active legacy configurations. No removal of engine until migration is proven.
6. Sources and shared polish: distinct source scope, clearer cards, consolidated refresh where equivalent, grouped Apply/Discard, no redundant Close in embedded pages; preserve standalone navigation and unsaved edits.

Review each stage against CI. Tests of presentation components are not full live Plasma tests. Avoid repetitive manual checklists; one consolidated smoke test at the end. No version bump or main merge during this branch.

Initial Library/Sources polish: moved secondary Library view controls into a View popup without changing preference storage; usage captions default off for this window session (statistics remain accessible), selection-only actions hidden when no selection applies. Source cards distinguish folder name/path, group pending changes and hide Close only when embedded. Page-level source rescan retained because it has local scanner and metadata-refresh semantics; no refresh behavior removed until equivalence is verified. Folder tree, gallery pages and legacy migration still pending.

Folder sidebar now builds expandable structural parent nodes from configured source roots; folders containing direct images keep exact-folder selection, and structural-only folders expand/collapse without changing the active filter. Multiple roots retain distinct full-path keys. JavaScript regression assertions cover nesting, direct-image counts, collapsed branches, multiple roots and out-of-source paths. CI pending.

Collections and Sets browsing/editor pass: collections open saved records in read-only browsing mode, use explicit Edit/New, show available cover art and default to Sets when a saved collection contains sets only. Draft save/discard and folder exclusions retained. Sets now land on a searchable visual gallery, with individual activation/edit/delete actions and responsive monitor-aspect editor cards. External library and bulk review entry points still open the editor; dirty edits require confirmation. Standalone set window retains Close. Automated GUI navigation checks pending; no native or persistence schema changes.

Added offscreen GalleryNavigation tests exercising the actual collection page with temporary catalogue records and the actual sets page with a simulated engine: browse/edit boundaries, discard without persistence, explicit new drafts, gallery filtering, activation routing and externally requested draft assignment. These tests have not yet run.

CI run 47911091926 failed in two new gallery button-click assertions. The first occurred immediately after showing Collections; it left Sets hidden for the subsequent test. Added explicit visibility/geometry waits before simulated clicks and independent cleanup/reset between tests. This is a proposed correction to the test harness, not evidence of a passing GUI. Removed duplicated collection reload button (retained in the collection menu), and kept browse-mode context selection visually neutral.

Displays/Sources final presentation pass: removed normal legacy enablement in Displays and desktop configuration; existing linked configurations are preserved and offered an explicit disable-only recovery action. Connected peers are validated through the existing native request; offline peers can be unlinked after reconnection. No automatic migration, no deletion of runtime, no new persistent settings. Added Sources summary cards and aspect-ratio distribution based on actual scanner metadata (including unknown dimensions), retained local scanner refresh and standalone Close. Playback advanced action gains a settings icon. CI and visual verification pending.

## Desktop visual review — 7 December 2026

Initial Library loading failed on two invalid QML separators in thumbnail controls; corrected in 8eef826. CI #15 passed the new component-loading gate for all six workspace pages. User subsequently confirmed the interface opened, praised Sources and accepted the other pages, with a specific issue in the Displays action-column alignment. Final targeted changes: uniform 175 px preview frames using PreserveAspectFit, fixed action-column width and top alignment, advanced-details arrow, consistent margins, rename/remember icon and shared Refresh explicitly forwarding to Displays (standalone retains its own refresh). Expanded details and wrapped text may still grow cards naturally. Sources and remaining accepted layouts left unchanged. Final CI and desktop verification pending. Feature freeze before release; no version bump or merge yet.

Final validation: CI #16 passed at 9c959a8 (12 C++/QML suites and nine JavaScript test files). User confirmed the final desktop smoke check succeeded on 7 December 2026. No further interface or engine changes required for v1.5.0. Preserve the tested code and record the release version in metadata only.

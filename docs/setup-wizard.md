# Arcane Setup Wizard — v1.6.0

## Approved journey

Welcome → Displays → Sources → Companion sets → Playback → Review and apply → Complete.

The wizard is optional and re-openable; existing setups are never silently replaced. The v1.5.0 main branch remains the stable baseline.

## Transaction and recovery design

- Drafts are disposable; scanning, inventory and preview must not write to the live catalogue or playback configuration. Explicit Apply is the only future mutation boundary.
- Display registrations require conservative identity checks, fresh hardware resolution at Apply and explicit port-binding consent where needed. Keep existing IDs, offline records and assignments.
- Sources use existing canonical folder rules. A preview scanner is separate from the live source scanner; unknown or unavailable files must not be presented as known images.
- Companion candidates use existing filename/folder evidence and explicit approval; aspect ratio alone is not evidence of a relationship. Validate readability, uniqueness and exact member identities again when saving.
- Design a single locked optimistic catalogue transaction for display/source/collection/set edits, preserving unrelated fields. Do not chain independent saves and call them atomic. Detect stale snapshots and require a new review.
- Live playback application is a separate phase, with explicit per-operation results and recovery. Catalogue commits and asynchronous physical endpoint changes are not a distributed atomic transaction. If playback cannot apply, report precisely what was saved and what did not change, permit safe retry, and do not overwrite unrelated edits during recovery.
- First-run detection and skip/completion persistence are deferred until the real setup flow succeeds. Do not auto-launch an unfinished wizard.

## Implementation phases

1. Navigation, read-only inventory, isolated editable source draft and cancel/reopen tests. **Implemented as a development preview** (manual workspace entry, no Apply, no persistent changes).
2. Draft display registration/naming/identification, source scan readiness and review of unavailable folders.
3. Draft companion-set approval and playback selection, with eligibility and existing-configuration safeguards.
4. Native atomic catalogue commit, optimistic conflict and error-injection tests; explicit live playback handoff and recovery.
5. First-run/skip/reopen, visual polish, accessibility, full QML integration tests and a consolidated real Plasma smoke test.

No version bump, no main merge, and no changes to existing playback semantics in phase 1.

## Phase 2 increment

CI #20 compiled all seven workspace components but failed the new wizard test at its folder-add assertion: the native scanner accepts a local file URL, whereas the fixture passed an absolute filesystem path. The test now exercises both rejection of the plain path and acceptance of the FolderDialog-style URL, waits for all 14 fixture wallpapers and checks indexed ratios. The workspace creates the popup with an explicit content-item parent. Existing matched displays support a temporary name draft, fresh discovery and explicit Identify requests; registration and ambiguous identity handling remain deferred. No catalogue mutation or automatic first-run launch is enabled. New CI results pending.

CI #21 passed the complete configured suite at eaec763. The next increment adds explicitly staged registrations for new/unverified screens only, with serial preference and explicit port-binding approval. Ambiguous existing identities must be resolved in the existing Displays manager, avoiding silent replacement. Draft registrations are checked against refreshed hardware, and source rows distinguish ready, pending, unavailable and disabled. Added pure JS validation tests and unavailable-folder QML coverage. No Apply or persistent catalogue writes; this remains a development preview. CI pending for this increment.

CI #22 passed at 4e82032. The companion increment reuses bulkProposals with the explicitly scanned draft sources, existing eligible local displays and non-persistent IDs for confirmed new registrations. New display tags are provisional aspect-category hints; relationship evidence is still required by the shared algorithm. Ready proposals have image/display previews and individual explicit approval; existing or uncertain matches cannot be approved. Editing source scope or display mappings invalidates old approvals. Manual ambiguous review remains in Sets. The draft test checks the real fixture scan, two reliable candidates, no default approval, rejection of uncertain approval and invalidation after a source change. Registration-to-persistent-ID mapping, native commit and playback remain pending. CI for this increment pending.

CI #23: native/QML build succeeded and the full QML suite passed, including the companion draft workflow. The existing playback_timer_test failed without identifying its assertion, before the JS runner; therefore the overall run is not green. Its coarse fixed sleep around the 5-second timer is replaced with a precise bounded signal wait (8-second watchdog); the production timer is unchanged and timeout/running/remaining assertions remain. Playback draft now defaults to Keep current playback, supports explicit independent or sync targets and 5-second to 24-hour intervals, and checks exact-layout compatibility across all saved and approved sets. Existing groups, remote and legacy linked displays are excluded from changes. Proposed registrations are preview targets only and must be revalidated against live endpoints at Apply. No live handoff or catalogue writes. Collection-specific playback, native commit and first-run integration remain pending. New CI pending.

## Phase 4 — transaction foundation

CI #24 passed at e750dcd. The first native transaction increment adds `saveSetupEdits`: display label changes and explicit source folder edits share the existing lock, latest-file read, full schema validation and QSaveFile commit. It compares the native snapshot's display and source fields (including missing versus empty managed folders), preserves unrelated changes, and rejects empty edit requests. Tests cover invalid edits, stale snapshots, unrelated writes, legacy mode and lock contention. This API is not wired to Apply. New display registration and temporary ID mapping, companion sets, fresh hardware checks, review integration, and live playback recovery remain pending. CI for the new increment is not yet verified.

CI #25 passed at aee47a8 ([run](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47927932478)). The next native increment adds `saveSetupTransaction`, sharing the same lock and commit for names, source edits and new registrations. Raw screen identity input is resolved against the current catalogue inside the lock; changed, duplicate or ambiguous identities and missing port consent are rejected. Temporary connector IDs map to newly generated UUIDs only on successful save. The native API is not exposed to QML; a future Apply controller must gather fresh screen data rather than trusting a cached draft. Tests cover serial and port registration, stale and conflicting identities, rollback and mapping. Companion-set insertion and end-to-end Apply are still pending. CI for this increment pending.

CI #26 passed at d5e67a0 ([run](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47928969177)). The next increment inserts explicitly approved companion sets in the same native transaction as display registrations, names and sources. It remaps draft connector IDs to newly allocated UUIDs, requires uniquely connected display identities, rejects stale set/assignment snapshots, and shares canonical file/readability/duplicate membership validation with the existing companion batch API. Tests cover mixed successful commits, sets-only commits, invalid or duplicate candidates, disconnected displays, stale concurrent edits, and byte-for-byte preservation when validation fails. Source-scan membership and live endpoint eligibility must still be rechecked by the future Apply controller. No QML wiring, playback changes or setup-completion writes. CI pending.

CI #27 passed at 9902c92 ([run](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47929711744)). The native Apply controller now copies the reviewed request, scans sources on a worker, rejects unavailable sources, changed file membership and approved companions outside the reviewed sources, then reads fresh QScreen identities immediately before the locked transaction. Renamed display identities must still resolve uniquely. Cancellation before the commit prevents all writes; overlapping requests are rejected. The isolated native test covers cancellation, source changes, missing files, stale snapshots, disconnected identities and successful mixed Apply. This is a native-only increment: not yet linked into the QML plugin, no Apply button, no endpoint playback eligibility or live handoff, no setup-completion writes. CI pending.

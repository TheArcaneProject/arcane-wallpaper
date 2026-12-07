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

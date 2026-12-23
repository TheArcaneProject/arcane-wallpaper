# Advanced collection playback — v1.7.0 development

The development branch incorporates public v1.6.1; keep stable main unchanged. The user's actual use case is a narrative wallpaper collection whose opening image and order must survive subsequent cycles. Current queue editing is temporary; history is a read-only record. Do not modify existing shuffled behaviour until a complete opt-in sequential path is implemented and verified.

## Proposed phases

1. **Collection-owned sequence.** Add optional saved mode (shuffle by default, custom sequence, natural filename order) and separate order for individual image identities and saved-set IDs. Existing records without new fields retain current behaviour. Edit the entire saved sequence from Collections, including current/history items. Save/Discard and native optimistic conflict checks must cover the new fields; no automatic migration that changes playback. Preserve manual membership and folder-backed rules. Missing/unreadable/temporarily incompatible entries remain in the saved sequence, are filtered only in runtime and recover on return. Newly discovered eligible entries append in deterministic natural filename order; filename mode sorts the complete effective pool. Images and sets remain distinct.
2. **Independent sequential playback.** Keep the persistent source-keyed session, derive the remainder from saved order and anchor, repeat from the first entry at cycle boundary, preserve pause and actual history. Current image should remain on screen when a saved sequence is edited unless removed/ineligible. Handle explicit Play now, Previous and temporary queue edits without rewriting the permanent order; define how temporary overrides expire, disable reshuffle in sequential mode. Revalidate eligible membership after scans, never replace saved session on transient failure. Test wrap, source switching, restart, missing/restored files, edits during playback and independent display isolation.
3. **Synchronised sequential playback.** Apply same order semantics to compatible complete saved-set IDs using native rotation engine and its persistent session. Exact group membership and readable assets remain mandatory. Existing group settings and independent bindings are preserved. Include native and real Plasma tests.
4. **Mixed-monitor collection compatibility.** Add opt-in per-collection display filtering (all images remains legacy default; suitable aspect fill with explicit crop threshold, and explicit assignments where requested). Distinguish mathematical ratio, display suitability and relationship evidence. Do not infer companion relationships from aspect alone. Existing assignments/explicit tags should be respected in compatibility-aware modes; unknown/ambiguous matches must not silently override manual choices. No original artwork modifications.
5. **Multiple collections / playback profiles.** Design saved display-to-collection-list mappings and explicit combination policy (e.g. play each collection as a block or shuffle eligible union), deduplication, priority and session identity. Keep existing single collection bindings until migration is explicitly tested. Do not automatically combine ordered narratives with shuffled collections. Profile application should validate fresh displays and saved groups, and must not disable an existing group without explicit approval.

## Initial implementation

Pure sequence helpers in `contents/ui/collectionSequence.js` establish deterministic order, eligibility filtering, natural filename ordering, manual move operations and repeat-from-start navigation; automated JS tests cover duplicates, missing/restored members, large filename numbers and repeated cycles. This module is intentionally not connected to the catalogue or runtime yet. No visible new feature or playback change at this checkpoint.

## Persistence and editor checkpoint

Optional orderMode, imageOrder and setOrder fields are saved atomically with collection edits, defaulting to shuffle for legacy records. The editor presents numbered wallpaper/set lists and First/Up/Down/Last controls. Filename mode uses natural filename/set-name ordering. Folder-backed unavailable entries retain their saved positions without changing membership. Legacy save methods preserve preferences; deleting a set removes its order reference. Native regression checks cover reload, stale edits, malformed input, folder retention and set deletion. The editor explicitly states that live sequential playback is not yet enabled.

Next: verify CI and desktop persistence/Discard, then integrate independent runtime. Validate with CI and desktop checks before main merge.

## Deferred concepts

Arcane Chromatics (optional spatial wallpaper colour maps), Arcane Optimiser (non-destructive image preparation), rendering resolution/performance tuning (benchmark first), AUR packaging and donation setup. No implementation in this milestone.

## Inline sequence editor refinement

Desktop feedback identified the blocking modal and tiny thumbnails as usability issues. Sequence editing now occupies the collection workspace itself, using the existing wallpaper/set tabs, adjustable artwork grid, position overlays and explicit move controls. All set members are previewed. Back to collection retains draft edits and the original Save/Discard controls remain available. Drag-and-drop and other modal-dialog behaviour are deferred; no runtime or persistence changes in this refinement.

## Independent sequential playback

The native collection endpoint publishes the mode and available saved-image order, mapped to the exact playable URL spellings. Independent playback derives a deterministic eligible order, preserving the current eligible anchor and history on preference changes. A new session starts at the first entry; the remainder is rebuilt from the current anchor if the effective order or mode changes. Temporary queue edits (including skip and play now) are persisted with the session and retained until the cycle completes or the effective order/mode changes. Previous/forward history does not rewrite the saved collection. Selecting an eligible image explicitly starts the remainder after that image. Cycle completion restores the complete saved order, starting at its first eligible entry. Reshuffle is disabled in sequential modes; changing back to Shuffle retains the current eligible anchor and rebuilds a normal random remainder. Existing group, folder and Wallhaven playback remain unchanged. No catalogue membership changes. Synchronised set order is still pending.

## Desktop acceptance — independent sequence

CI #58 passed on `1a68af9`; desktop acceptance reported 62/62 passed on 2026-12-11. The accepted scope covers independent custom and filename rotation, deterministic repetition, previous/forward history, temporary queue edits and undo, saved order changes, restart/pause persistence, shuffle compatibility, membership changes, timed rotation and display isolation.

Follow-up UX findings (not runtime failures):
- Add wallpapers picker needs Shift-click range selection consistent with the Library, retaining individual and Ctrl selection.
- Collection browsing gallery should show the effective saved custom/filename order and sequence numbers for wallpapers and sets, without altering membership or the normal shuffle view. Unavailable entries remain retained in the saved sequence.
- Permanent sequence editor should support drag-and-drop, retaining First/Up/Down/Last and explicit Save/Discard.
- Put Save collection to the left of Discard/Done.
- Directly switching a synchronised group's collection should not require stopping synchronisation; integrate with group ordering, preserving group identity, membership, timer/pause and previous independent bindings. Validate availability before switching.
- Deliberately mismatched portrait images demonstrated excessive aspect-fill cropping. Consider opt-in Fit, Fit with blurred background and Centre as separate rendering work; retain existing Fill default and never alter original files. Distinguish rendering from collection eligibility filtering.

No code changes in this acceptance checkpoint. Main remains unchanged.

## Collection interface refinement

The Add wallpapers picker now supports inclusive additive Shift-click ranges using the visible search order, while retaining single-click toggling and existing selections. The gallery uses the saved/draft sequence for custom and filename modes with numbered tiles, leaving shuffle order unchanged and retaining offline entries in the editor only. Custom sequence tiles support left/right relative drag/drop with stale-order checks and existing movement controls; Save remains explicit and sits to the left of Discard. No runtime, native catalogue or synchronised playback changes. Desktop gesture verification remains necessary; drag targets are visible tiles (edge autoscroll not included).

## Synchronised sequence runtime

Group rotation now has an opt-in ordered path for collection set IDs with exact readable membership. Saved custom order is followed by new sets sorted naturally by name; filename mode sorts all eligible sets by name. The displayed history position is separate from the sequence anchor, temporary queue edits persist for the current cycle, and wrap starts at the first eligible set. Changes to eligible order rebuild the remainder without replacing an eligible current set; existing shuffle groups are unchanged. Group sessions store optional sequence metadata without changing the file schema. Reshuffle is disabled for sequential groups. The explicit direct collection-switching UI is a separate increment. Existing group session storage remains per group/current source, not a separate remembered session for every collection.

## Direct synchronised collection switching

Playback > Change and Collections > Play on > Switch synchronised collection reuse the active group ID, preserve its membership and pause state, and retain interval unless explicitly edited. The catalogue validates an optimistic group snapshot and a complete readable compatible set pool under the same write lock; rejected switches leave the previous arrangement intact. Independent bindings are not altered. A single matching active arrangement is suggested automatically, multiple matching arrangements require explicit choice. Starting a new arrangement remains available. Current eligible set is retained when possible; otherwise the new sequence starts at its first eligible set. Sessions remain per group/current source, not per previously used collection.

## Super Sets — scheduling foundation (v1.9 development)

A Super Set references existing Single Monitor and Multi-Monitor sets by their stable
collection IDs. It does not copy artwork, create companion scenes, or change child
memberships or order. No nested Super Sets initially.

- The outer order selects whole sets (Shuffle, Filename/name order or Custom).
  Each selected child plays one complete eligible cycle in its own saved order.
  Shuffle does not select the same child twice before the available outer cycle
  finishes, and does not repeat an eligible entry inside a child cycle.
- The same image may intentionally belong to different child sets. Do not
  deduplicate across sets or flatten the two queues into a global shuffle.
- Next Set skips the remaining entries of the current child. Normal Next
  advances one frame, including the boundary between children.
- A Single Monitor child requires an explicit compatible destination display.
  Other displays may keep their current image, continue independent playback,
  use all compatible wallpapers or use a specified fallback set. Fallback
  activity must not consume the primary child's queue. A Multi-Monitor child
  must have a complete matching display layout; it supersedes fallback actions.
  Never infer companion scenes solely from aspect ratio.
- The primary scheduler receives eligible stable IDs, already sorted naturally
  or in stored custom order by its caller. An unchanged catalogue refresh
  preserves both queues. Missing entries are omitted from the remaining queue
  without forgetting those already visited; newly eligible unseen entries enter
  the remainder. Entirely unavailable children do not stall a playable cycle.
  An outage affecting all children preserves progress rather than clearing it.
- Session state includes the current child/entry and both visited/remainder
  lists. The persistence adapter must scope this to the Super Set and display
  arrangement, validate it on restore, and preserve the existing timer and
  history semantics. Store references rather than duplicating image paths.
  Deleting a Super Set must not delete its children or original artwork.

The timer-independent native scheduler and display-action planner are implemented
in `native/supersetrotation.h` and `native/supersetframe.h`, with a CTest target
covering ordered/shuffled blocks, session state, eligibility changes, skipped
children, invalid input and mixed display routing. The planner emits actions;
it does not resolve fallback images or change playback. Neither helper is
connected to the live runtime in this checkpoint.

Remaining implementation: catalogue schema and transactional CRUD (including
backup/import validation), group-level playback arbitration and session storage
(including previous/forward, temporary queue edits, pause, interval and
disconnect recovery), actual independent/fallback image selection and safe
transition back to normal playback, Sets editor and Now Displaying controls,
native/QML integration regressions and desktop acceptance. No production
playback or configuration migration at this checkpoint.

### Super Set catalogue and model checkpoint

The optional schema-v1 `superSets` object stores profile UUIDs, a name and
outer `orderMode`, registered display IDs in `members`, and ordered
`children` records referencing existing collection UUIDs. Each child declares
`kind` (`single` or `multi`); a single child names its destination
`displayId`. `fallbacks` maps uncovered display IDs to a policy
(`keep`, `independent`, `compatible`, or `set` with a collection UUID).
The default for an uncovered display without an explicit policy is keep.
Empty and duplicate child lists, unknown IDs, nested profiles and invalid
policies are rejected. Existing catalogue files need no migration; save/delete
uses the normal atomic file lock and optimistic record checking. Deleting a
referenced collection is rejected until the reference is explicitly removed;
deleting the profile leaves its children, scenes and normal bindings intact.
Backups capture and validate these definitions with the existing catalogue.

`SuperSetModel` connects the catalogue records and caller-supplied eligible
independent/scene pools to the scheduler and display-action planner.
It respects saved order and natural ordering, rejects partial multi-display
frames, and supplies a versioned JSON representation of scheduler progress,
scoped to a profile and display arrangement. A caller must supply compatible
readable independent pools (including folder-backed and exclusion rules)
and complete scene pools from the existing playback resolvers. The model does
not scan folders or execute fallback actions. Session serialization is tested,
but no new session file is written by the live runtime yet.

This remains an internal checkpoint: the actual timer/runtime and endpoint
handover, fallback execution, playback controls, editor and desktop acceptance
are still outstanding. No normal playback path is switched to Super Sets.

### Live Super Set playback and editor

The active profile and interval are recorded separately from ordinary display
bindings and rotation groups. Only one Super Set is active at a time;
starting one while an overlapping synchronised arrangement is enabled is
rejected (stop that arrangement explicitly first). Starting/stopping a Super
Set never overwrites the previous independent collection binding. Active
profiles must be stopped before editing/deleting their definitions; live
changes to referenced child collections remain supported.

The process-wide runtime owns the primary timer, ordered/shuffled child
progress, bounded previous/forward history and pause state. Separate fallback
queues advance on primary transitions and do not consume primary entries.
"Continue Independent" releases a display to its existing timer/binding;
"Keep Current" retains the current artwork without advancing it. Compatible
fallbacks use the existing display's library eligibility; specific set
fallbacks use its existing membership and saved order. Single Monitor
children use explicit collection membership and per-display exclusions,
including asynchronous folder source scanning. Complete Multi-Monitor scenes
take precedence over every fallback. Missing artwork is skipped or the
rotation suspends if no primary artwork is available. Fallback queues are
transient; the primary cycle, visible history position and pause state are
saved with the configuration playback session.

The Sets page's Super Sets editor exposes display membership, referenced
children, destination displays, parent order, fallback policy, save/delete
and play/stop. Now Displaying exposes current child context, playback
transport and Next Set. Temporary queue editing and reshuffle controls are
not offered for this new nested scheduler; change saved order in the
corresponding set/profile instead. Ordinary playback controls are unchanged.
Desktop acceptance is required for actual monitor handover and the editor.

### Catalogue workspace refinement

The user-facing name is Catalogue; the existing optional `superSets` and
`activeSuperSet` storage keys and session format are deliberately retained.
Catalogues appear alongside ordinary sets in the Sets sidebar. New Catalogue
uses an inline multi-select set picker, previews, explicit list ordering and
the original set's playback-mode label/context menu. Editing and saving uses
the listed set order (custom); old saved profiles retain their existing mode
until edited. Changing a child's mode changes the original set immediately,
including when it is used elsewhere.

Infer participating displays from the common complete scene arrangement;
incompatible or inconsistent multi-monitor arrangements cannot be saved.
Single-monitor-only Catalogues use available local displays, retaining
temporarily disconnected explicitly assigned displays. Single-monitor
destinations are configured on the child row; uncovered policies appear
only for displays that need a fallback, and apply throughout the Catalogue.
The initial interval inherits the corresponding existing group or available
display interval (five minutes if unavailable); subsequent changes use
Now Displaying. A reviewed start atomically disables overlapping saved
arrangements without deleting their configuration. Explicit normal
synchronised playback replaces an overlapping active Catalogue; a confirmed
independent switch likewise stops Catalogue playback atomically.

Now Displaying shows current child and eligible cycle progress, with the
existing transport and Next Set. Temporary queue reordering remains outside
Catalogue playback. The separate Library thumbnail refresh issue remains on
the polish backlog. Desktop validation is still required.

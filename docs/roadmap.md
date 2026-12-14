# Arcane Wallpaper roadmap

## Interface refinement — current development

- First: unify Sets navigation, expose the visual multi-monitor editor, make linked folders and active playback clear, and preserve all existing advanced actions and catalogue data.
- Next: refine monitor columns, physical desktop arrangement and full-desktop preview, then review remaining workspace pages. Existing cell/row drag-and-drop is retained; shared saved rows must remain protected by copy-on-edit.
- Subsequent milestone: mixed standalone and coordinated playback. Define scheduling, independent queue preservation, atomic transitions, per-monitor intervals and restart/disconnect handling before changing the rotation runtime. Explicit existing independent and synchronised modes remain available.
- No release/version bump until regression testing and real desktop verification.

## Verified playback baseline — 7 December 2026

The tested interactive-queue branch consolidates ten development commits on top of the prior main baseline, with no divergent commits. Tested code revision: `ac5b627`. The following desktop checks were explicitly reported passing by the user:

| Suite | Passed |
| --- | ---: |
| Synchronised session persistence (including duration editor correction) | 21/21 |
| Independent per-source session persistence | 20/20 |
| Countdown and playback interface | 15/15 |
| Interactive queue editing and regression | 19/19 |
| Total | 75/75 |

These results supersede the pending desktop statuses in the historical development notes below. Native compilation and test output for this consolidation were not independently observed; repeat the full local build and regression suite on main. No feature code changed in this documentation checkpoint.

Current scope: independent local playback and synchronised groups have restart-safe sessions, actual-timer countdowns and editable upcoming queues. Pause/resume and restart start fresh intervals. Undo is one-step, session-only and invalidated by navigation or source/eligibility changes. History is read-only. Legacy duo and Wallhaven are outside the new queue/countdown scope. Independent state is stored in each existing Plasma wallpaper instance, not a separate global per-display store.

## v1.5.0 release consolidation — 7 December 2026

The final interface implementation at `9c959a8` passed CI #16 (21 suites/files) and the user-confirmed real Plasma smoke check. Version 1.5.0 consolidates folder-backed collections, bulk companion creation, automated testing and the approved six-page interface refinement. See [release notes](release-1.5.0.md). Earlier development-order lists below are retained as history.

### v1.6.0 release candidate — Arcane Setup Wizard

The implementation at `eb559c3` passed [CI #43](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47958779286) (13 native/QML suites and all configured JavaScript tests). The user confirmed the redesigned wizard and real Apply on 8 December 2026. See [v1.6.0 release notes](release-1.6.0.md) for implemented scope, limitations and outstanding validation. The original milestone goals below are retained for context; collection-specific playback selection remains deferred.

Promote the previously planned first-run wizard ahead of animated wallpapers and standalone manager development.

- Optional first-run onboarding; Skip and re-open from the Arcane menu or workspace.
- Detect/register/name displays with conservative identity matching; identify monitors without guessing.
- Select central sources and recursive scanning, show aspect-ratio inventory, optionally discover companion sets with explicit review.
- Choose independent or synchronised playback, appropriate collection/set membership and rotation intervals.
- Preview a complete configuration before applying; allow cancellation without changing live settings. Design conflict handling and rollback before implementation.
- Preserve existing catalogue, artwork and playback state; provide optional migration for existing users without forcing setup or silently replacing configurations.
- Reuse established native APIs and include isolated QML workflow tests plus a short real Plasma check.

After the wizard: investigate animated wallpapers, standalone management and broader packaging/distribution. No new features in the v1.5.0 release commit.

---

### Historical development order (superseded by the v1.5.0 milestone)

1. Confirm main builds, installs and retains current sessions.
2. Folder-backed collections: design live membership, explicit folder selection and recursive scan policy, deduplication, missing/unavailable source handling and safe integration with manual membership and existing playback persistence.
3. Conservative bulk companion-set creation, with preview and ambiguity handling.
4. Investigate animated wallpaper support without compromising static playback.
5. Standalone Arcane Wallpaper Manager architecture; revisit taskbar/window branding then.
6. First-run onboarding, packaging, release documentation and broader regression tests.

Keep Arcane Core optional; do not modify original artwork. Preserve catalogue and playback data. Retain the tested feature branches for historical reference.

---

## Consolidated baseline — 7 December 2026

The tested workspace-polish branch has been fast-forwarded into main (45 development commits, no divergence; tested code commit `8349b6e`). Earlier stage notes below describe historical implementation status and are superseded by this milestone where applicable.

- User reported all native tests passing on workspace-polish and the Collections QML loading fix working. The eight desktop playback regression checks passed: independent rotation, five-second intervals, queue order, playback commands, synchronised rotation, restoration of independent collections, monitor reconnection and restart persistence of collection/mode/interval.
- Central Library, Collections, Sets, Playback, Displays and Sources form the primary workspace. Original artwork, catalogue records and legacy fallback remain intact.
- Current queue/history/pause persistence is not established by these checks. The legacy duo queue is not exposed; countdown and direct queue editing remain unimplemented.
- Confirm a clean installation from main before changing playback internals. Existing feature branches remain available for history.

### Next development order

0. Playback mode usability pass: prominent independent and synchronised controls separate from inspection target; one-click return when a single arrangement is active, explicit arrangement chooser when several are active. Preserve prior sources and do not change rotation engines. Desktop verification pending.
1. Persistent playback state: independent and synchronised current item, queue, forward/back history and pause state; validate restored entries against current eligible sources, tolerate missing artwork and old catalogue/config records, and avoid replaying elapsed rotations on restart unless explicitly designed. Define migration and tests before implementation.
2. Live countdown for actual running timers, including pause and interval changes.
3. Interactive queue management (play next, skip and reorder).
4. Improve visibility of Independent / Synchronised playback mode and the route back to independent playback; user found the existing target-dependent action convoluted.
5. Folder-backed collections and conservative bulk companion set creation.
6. Animated wallpaper support investigation, onboarding, packaging and standalone management application feasibility.

Keep Arcane Core optional. Defer taskbar/window icon branding until the standalone application architecture is decided.

Standalone KDE Plasma wallpaper manager. No mandatory Arcane Core dependency. Preserve original artwork and existing settings, make basic workflows accessible without documentation, and support arbitrary display configurations.

## Current development
- Native context menu, monitor tags, recursive scanner, missing-folder warning: merged.
- Pair detection and linked duo playback: implemented on feature branches; automated tests passed and linked rotation including nested pairs confirmed on desktop. Remaining desktop regression checks before merging.
- Persistent catalogue: native storage foundation, schema validation and tests passed. No playback change.
- Display discovery: QScreen-based live inventory, conservative identity matching and diagnostic registration window; automated tests passed and live inventory verified (HDMI remains enumerated when powered off; DisplayPort disappears). Manual registration and identification overlay implemented; automated checks and live overlay placement confirmed. KScreen output numbering/priority verified on desktop; manual registration retained through disconnect/reconnect. Restart persistence still to verify.
- Central Display Manager: live registered wallpaper instance routing and shared duo controls implemented on feature branch; native tests passed; manager opened successfully; status colour correction pending regression checks.
- Library assignments: manual and bulk local image assignments and independent playback overrides implemented; pending tests. Automatic import and named set integration remain outstanding. Central library now combines active local scan results and dispatches immediate display requests by registered monitor identity; desktop regression checks pending.
- Disconnection policy for the future group engine: continue rotating by default, retain offline registrations and restore current set on reconnect; optional pause or temporary independent playback. Existing duo coordinator still waits for both instances.

## Next, in dependency order
1. Physical display discovery and stable identity mapping; distinguish identical monitors without guessing; identify displays visually; handle reconnects.
2. Central display manager and shared configuration, from one screen.
3. Library manual/bulk assignments and optional import of existing filename tags; preserve data and detect ambiguous migration.
4. Explicit arbitrary-size wallpaper sets and independent sync groups; integrate catalogue with playback and exclusions.
5. Mixed solo and linked rotation, persistence and restart behaviour.
6. Set previews and library usability.
7. First-run wizard, optional skip, re-open from menu, one-time migration for existing users and contextual help. Wizard only after underlying features work.
8. Regression tests, release documentation, packaging, KDE Store and AUR feasibility.

Do not require users to rename artwork. Automatic tag discovery remains optional. Display labels are not identities. Existing independent and linked playback must remain available during migration.

Library organisation stage: folder/favourite/assignment grouping, collapsible sections, filename/usage sorting and global size/group/sort preferences implemented on feature branch. Usage is aggregated across active unique local endpoints only. Custom collections, offline historical aggregation and additional filters remain future work.

Named sets stage: editor, image selection and per-display previews, persistent named membership, deletion and one-off coordinated activation for arbitrary numbers of independent local displays. Automated and desktop checks pending. Continuous group rotation and offline catch-up are not implemented yet.

Central library sources stage: persistent multiple folders, explicit migration from active display roots, independent enabled/recursive options, background scans and safe removal. Existing individual rotation roots unchanged until the shared playback migration. Companion discovery and shared rotation remain next stages.

Companion discovery and aspect-ratio navigation: image header metadata, ratio categories, monitor-fit suggestions, saved membership and tagged companion highlighting, conservative same-folder suggestions, and assisted draft set creation. Existing saved preferences are respected. Continuous set rotation remains outstanding.

Continuous rotation foundation: isolated native SetRotation engine and tests for arbitrary group membership, shared queue/history/timer, pause and independent group state. Connectivity is separate from membership; offline catch-up is modelled. Desktop integration and persistent group configuration remain outstanding.

Rotation groups configuration: optional schema-v1 rotationGroups records with UUID membership, disjoint groups, interval, disabled default, atomic conflict-checked updates and central editor. Existing saved sets are matched by exact membership. No live playback changes until routing is integrated.

Library usability pass 1: visible-order Shift ranges, additive Ctrl+Shift selection, gallery keyboard shortcuts, structured escaped metadata tooltips, source-relative folder labels, sidebar scrollbar gutter and persistent adjustable width. Grouped section packing and additional convenience features follow separately; playback integration remains untouched.

Library usability pass 2: independent section sorting (largest first by default), optional compact packing of adjacent small groups, persisted section display settings. Large groups remain row-virtualised. Existing selection logic follows packed visual order.

Live set playback integration: application-owned native runtime, explicit group enable/disable, catalogue polling, readable exact-membership sets, shared desktop controls and manager controls, endpoint catch-up, single-image override protection. Group settings persist; current set, pause and queue/history remain session-only pending restart state persistence. Named sets bypass solo tag/assignment/exclusion rules; group-specific exclusions and central solo-source migration remain pending.

## Revised priorities after live playback verification
Native and desktop live-set playback checks passed (user reported). Adopt [terminology](terminology.md). Collections are now the next core feature, ahead of cosmetic refinements:
1. Persistent manual collections, library creation and editing.
2. Central independent collection playback, active collection per registered display; keep legacy rotation as fallback when no collection is selected.
3. Collection selection for rotation groups; retain all compatible sets as the default for existing groups.
4. Folder-backed collections and conservative bulk import of discovered companions as sets.
5. Persistent playback state, duration controls (5 seconds to 24 hours), thumbnail status/selection distinction, unified Display Manager and group controls.
6. Group exclusions/favourites, remaining library usability, performance, first-run and release regression checks.

Independent collection playback: persistent per-display active collection UUID, manual readable local image pool, existing per-display interval/pause/history and rotation engine, group/legacy duo precedence, folder fallback when cleared, collection deletion clears bindings atomically. Collection selection from Collections → Display playback. Collections override legacy tags and explicit image assignments for that display; solo exclusions still apply. Queue/history are reset when switching sources; per-collection queue persistence, group collection filtering and folder-backed collections remain pending. An empty/unreadable collection does not silently fall back to an unrelated folder.

Synchronised collection playback: optional persistent collectionId on rotation groups, legacy default all compatible sets, exact-membership/readability checks applied after collection filtering. Active changes reconfigure the shared engine; excluded set activation is rejected. Empty selected collections never broaden to all sets; groups stop advancing and keep the last image. Collection deletion is blocked while any group references it. Native tests cover filtering, edits, deletion protection, persistence and fallback. Desktop verification pending.

Unified interface stage: library window becomes the primary workspace; collection, set, display, group and source editors are embedded pages, with existing standalone entry points retained for compatibility. Playback page and queue integration follow within this feature branch. Native menus remain native. Existing gallery layout and editor validation are preserved.

Unified workspace playback overview: registered displays and enabled groups expose live current image/set, remaining queue (forward history first), previous history, pause/next/previous/reshuffle controls. Queue is a read-only snapshot of the current rotation cycle; a new cycle is not predicted. Legacy duo queue is not exposed. Countdown, direct queue edits, history persistence improvements and native-menu branding remain separate follow-ups. Desktop validation pending.

Workspace refinement: lazy embedded pages keep optional native-plugin failures isolated, direct collection-to-display/group selection is available in Collections, and a bundled Arcane SVG brands the native desktop submenu without changing KDE menu rendering. Group quick selection may save the collection binding even if enabling fails; error is shown. Queue and native icon regression assertions added. Rich menus, drag/reorder, countdown and further navigation refinements remain pending.

Flexible rotation intervals: second-resolution range 5–86400 seconds, shared hour/minute/second editor in Playback, group editor, local display settings and Plasma configuration. Legacy minutes remain readable and are retained as a rounded-up fallback; changing an interval preserves current item and queue, and restarts the active timer. Legacy duo leader rule remains; set groups use shared duration. Display manager shows a thumbnail of the live registered display's current image. Native boundary/persistence tests added; countdown and full card redesign remain pending.

Playback refinement: main workspace has six tabs; synchronised playback is started directly by selecting displays, compatible sets/collection and interval, from Playback or Collections. Internal group records are reused for exact membership; existing incompatible overlapping saved arrangements require explicit editing/removal in Advanced playback. Returning to independent disables the arrangement and retains individual collection bindings. Follow-window-display is enabled by default, persisted globally and resolves the Qt window screen through registered display identity; manual target changes remain possible. Existing advanced group editor is retained inside Playback for migration/conflict recovery.

Display card refinement: responsive preview / summary / action columns, current image, resolution, exact logical aspect ratio, collection or synchronised source, actual interval and pause/running status, compact registration and identify controls. Hardware diagnostics and legacy duo controls are collapsed by default. Offline registrations remain visible. UI still requires desktop verification.

Interface polish: source scanner reports per-source file count, folders containing images, logical bytes and last scan time, plus deduplicated totals. Sources page exposes committed scan state and indexed aspect ratios, with draft changes clearly distinguished; browse-source filters the Library to the scanned membership. Legacy unadopted sources are scanned for information only. Add/rescan actions move to the header; library sections gain expand/collapse all. Redundant Display-page playback shortcut removed. No playback changes.

Collections page redesigned around a persistent collection sidebar and responsive image/set gallery. Uses the existing library thumbnail sizing and selection helpers; Ctrl/Shift selection, Select all, right-click removal, add-image and add-set pickers, and an explicit save/discard workflow. A single Play on menu preserves independent and synchronised activation, while active collection bindings are shown separately from selection. Source browsing follows live managed scanner membership. Desktop verification pending.

Playback mode usability pass: the Playback page now shows independent and synchronised configuration side by side, with a direct Return to independent action independent of the inspected target. With multiple active arrangements, select exactly which arrangement to stop or change. Legacy duo remains separately configured. The target dropdown is for inspection and queue controls only; follow-window-display remains available. No native or catalogue changes.

Persistent playback phase 1: synchronised arrangements store current set, remaining shuffle queue, seen IDs, backward/forward history and pause in a separate atomic JSON session file beside the catalogue (`wallpaper-library.json.playback.json`). Restore at runtime startup only for enabled arrangements with matching membership and collection. Prune unavailable set IDs, append newly eligible sets, select a surviving next item when current disappears, and start a full interval rather than simulating elapsed time. Deliberate disable clears the session. Unknown or corrupt session file is preserved and ignored, with warning; no catalogue changes. Independent-display source-keyed persistence and countdown remain next phases. Native and desktop tests pending.

Duration editor correction: edits update the bounded submitted duration without rewriting spinboxes during intermediate input; the editor displays minimum/maximum hints when a draft is outside 5–86400 seconds. Plasma configuration avoids reloading the editor in response to its own changes. Successful Playback Apply normalises the displayed value. Desktop retest required, especially zero minutes followed by 30 seconds.

Persistent playback phase 2: user reported 21/21 synchronised desktop checks passing, including the duration editor correction. Independent local playback now keeps per-source current/rotation-anchor, seen/queue, forward/back history and pause snapshots in each Plasma wallpaper instance's existing configuration, under IndependentPlayback schema version 1. Initial migration uses the old Rotation/Playback snapshot only for a matching source. Group/legacy takeover suspends the independent session before changing the displayed artwork; returning restores the previous source's session. Invalid entries are ignored; malformed/unknown version documents are preserved. Empty transient pools do not discard saved sessions. Display interval remains display-wide; Wallhaven and legacy duo persistence are unchanged. Per-containment storage follows Plasma's existing configuration ownership, not a new global UUID-indexed state store. Desktop verification pending. Next UI pass: countdown, inline Apply interval, grouped transport controls and preview space.

Persistent playback phase 2 desktop validation: user reported 20/20 independent persistence checks passed (restart, collection switching, group takeover and restoration, display isolation), bringing total persistence checks to 41/41. Countdown foundation: local independent playback uses an actual native repeating QTimer when the endpoint is available; synchronised groups expose their existing QTimer remainingTime. Read remaining time on demand without inserting rapidly changing values into library/registry snapshots or persisted sessions. The original QML timer remains fallback and Wallhaven timer. Both native timers use precise Qt timers. Pause stops the timer and resume starts a fresh full interval, matching existing semantics; no elapsed-time catch-up on restart. Automated native checks and desktop verification pending.

Countdown UI pass: live remaining-time readout and elapsed progress bar, sampled separately from the existing queue refresh. Explicit paused/offline/stopped presentation, inline interval Apply, grouped media transport controls, separate shuffle action, compact mode cards and larger preview area; redundant Back to library removed. No queue editing or persistent countdown position. Desktop verification pending.

Countdown verification: user reported all 15 desktop checks passed (56/56 cumulative persistence and countdown checks). Interactive queue foundation: synchronised queue actions use stable IDs and an optimistic current/upcoming snapshot, merge forward history into the edited remainder, support play now/next, move before/after, skip for current cycle and one-step in-session undo. Edits do not reset the timer except Play now; edits are saved by existing session persistence. Undo clears on navigation/catalogue changes and is not persisted. Native tests pending.

Independent queue editing: same actions and optimistic order/current guards as synchronised playback, with per-instance undo snapshots checked against the current source, visible item, eligibility and remaining order. Explicit editing consolidates forward navigation into the editable queue, updates seen IDs to preserve cycle semantics, and persists via the existing independent session store. Undo is one step, session-only, invalidated by navigation/source/eligibility changes; Play now is not undoable. JS regression assertions added. Desktop/native verification pending.

Queue workspace interface: upcoming rows expose play now, play next, move up/down and skip-cycle actions via right-click or row menu, plus drag handles with insertion indicators and a one-step Undo button. History remains read-only. Drag/menu snapshots retain the original target, current item and order; stale edits are rejected rather than applied to a different queue. Drag operates on visible rows; menu movement is available as an alternative. Countdown/interval controls are unchanged. Desktop verification pending.

Folder-backed collections: optional local folder rules with independent enabled/recursive switches, canonical per-collection exclusions and manual/derived/hybrid membership. Collections page shows effective members, origin and status, with a folder/exclusion editor sharing the existing Save/Discard transaction. Independent endpoints scan active folder rules asynchronously using the existing 30-second scanner; collection folder rules are independent of central Library sources. Existing manual collections and sets remain schema-v1 compatible. When any enabled root is unavailable or awaiting its initial scan, independent playback stops advancing without pruning the saved session; resumes when the scan is complete. Disabling/removing a folder deliberately removes its membership. No automatic set creation, and artwork is never modified. Native checks and desktop verification pending.

Folder-backed collections verified on desktop: user reported 24/24 checks passing, including live discovery, hybrid/exclusions, restart and unavailable-folder recovery; cumulative 99/99. Bulk companion-set stage: explicit input scope only, matching filename stems with distinct tags or a single complete uniquely tagged group in explicit Duo/Set(s) ancestry; uncertain, incomplete and conflicting candidates remain review-only. Display assignment uses existing explicit assignment/tag/unique close-aspect rules; ratio alone never establishes companionship. Native atomic batch save validates readable distinct files and known display identities, rejects exact duplicate mappings (including races and within the batch), and optionally appends newly created IDs to an existing collection without replacing its contents. No automatic pairing, original-file changes or playback activation. Verification pending.

Bulk companion review UI: Sets page folder picker (recursive optional), Library multi-selection action, separate asynchronous scan/metadata index, explicit Discover action, previews and per-display labels, editable proposed names, unchecked ready proposals with Approve all ready convenience, read-only existing/ambiguous categories and routing to saved/manual set editor. Save approved rows in one transaction with optional existing collection destination. External folder candidates are included in manual set picker suggestions. No automatic application or modification of originals. Native and desktop verification pending.

Automated testing foundation: dedicated test runner, staged native QML plugin, isolated Qt Quick bulk companion workflow and GitHub Actions on pushes/PRs. Real Plasma integration and physical display checks remain manual; initial CI and local runner verification pending. No feature behaviour changes in this stage.

Release consolidation: automated regression CI run #1 passed all 21 suites/files at 95bc608 (11 native, 1 QML integration, 9 JavaScript). Automated testing branch fast-forwarded into bulk companion development at 2078d3e; subsequent changes are release documentation only. Bulk companion dialog workflow has automated coverage with simulated displays, but live Plasma entry points and current wallpaper playback still require a short desktop smoke check. Keep main and the release version unchanged until this check succeeds. See docs/release-1.5.0.md for release gate and notes.

User confirmed final bulk companion smoke checks passed; release held for requested six-page interface refinement. See docs/interface-refinement.md. First stage centres playback transport and separates library active-display status from selection; native engine untouched. New QML presentation tests pending CI.

Setup Wizard development begins on feature/setup-wizard from the v1.5.0 baseline. See [setup wizard design](setup-wizard.md). Phase 1 is explicitly a non-persisting development preview; first-run launch, apply and live playback changes are deferred.


## Approved visual identity overhaul

First increment: Arcane emblem and typography, icon-led navigation with active underline, Now Displaying label, prominent wizard/source actions, internal original-image preview (double click/Space, zoom, navigation, details, external-open retained), collapsible Sets categories and compact proportional group cards. Keep existing sidebar resizing, selection, source and playback actions. Pending: consolidated Library controls and artwork-first layout, preview-on-display, selectable desktop arrangement, wizard refresh and real Plasma verification. No catalogue or rotation changes in this increment.


Second increment: compact artwork-first Library tiles (detailed captions remain optional), consolidated filter/selection toolbar, non-mutating illustrative display-fit preview, shared detected desktop geometry and selectable display details, wizard existing-setup shortcut and modern terminology/linked-folder explanation. Pending wizard-native creation of linked collections, explicit collection selection for new synchronised rotation, review visual and completion destinations; do not bypass existing reviewed transaction or claim these are implemented. Now Displaying layout preserved. CI and Plasma checks pending.

Desktop feedback: native-style tab content was invisible despite successful component-load CI. Replace with explicit labelled vector navigation, centred at a maximum 680 logical pixels, caller-owned navigation state, bespoke wizard button, and visible pending source changes with explicit Apply. Preserve draft persistence semantics; add instantiated presentation tests for all five labels/icons, geometry, navigation and wizard activation. Desktop appearance still needs verification.

Desktop feedback: enlarged navigation (900 logical pixels maximum, 30px glyphs, 14px labels, 80px height), keyboard-only focus outline, larger wizard. Replace preview's implicit-dimension calculations with a tested artwork canvas driven by loaded source dimensions; explicit crop mode, loading/error states, pan/zoom. Native WindowIdentity sets only the library QWindow icon, never the plasmashell application icon or desktop-file identity; compositor may still group under Plasma on Wayland. CI and live desktop verification pending.

Preview interaction refinement: Ctrl+wheel requests bounded 1–4x cursor-centred zoom, explicit left-drag panning, F resets original fit, existing arrows/Escape and slider retained. Display crop remains non-mutating and does not accept zoom. Test actual wheel/drag input with fixture image. Taskbar identity remains deferred: per-window icon works for the title bar, but Qt Wayland takes the app ID from process-wide desktopFileName; do not change plasmashell identity. Investigate independent manager process or a supported per-window mechanism separately. CI/live verification pending.

Visual refinement pass: shared Arcane button, tool button, combo box, text field, slider palette and selection surface across workspace pages. Library search centred, filter to right, browse/sort/view controls right-aligned, selection actions adjacent to gallery heading, compact folder tree and flat artwork tiles. Keep assignment/display actions prominent; move remaining actions to More menu and expose preview/favourite/exclusion via image context menu. Statistics retains its existing global dashboard. Sets has compact headings, resize handle (session-local width), lighter artwork tiles and right-aligned thumbnail controls. Now Displaying, Displays, Sources and editors adopt shared controls; retain meaningful playback/status/warning surfaces. No playback or persistence changes. Desktop verification and CI pending.

Desktop regression: Plasma host style hid button/combobox content after replacing native backgrounds. Scope Basic style explicitly to Arcane controls, explicitly render icon/text and combo text/indicator; retain native semantics and popup behaviour, no global style change. Add rendered-pixel checks of text, icon-only controls, action-bound buttons and dropdown indicator, plus a second test under Fusion host style. Actual Breeze desktop remains to be verified.

### Appearance foundation
Wallpaper Engine workspace now consumes a shared semantic palette with custom, system and optional Arcane Core modes. Explicit preferences are isolated in `$XDG_CONFIG_HOME/arcane/wallpaper-appearance.ini`; the established purple default and legacy Nightshade are retained until explicit configuration. Core uses the existing session-bus GetPalette method and AccentChanged/ThemeChanged notifications, with bounded asynchronous requests and a custom-accent fallback. No Core writes or mandatory runtime service. Basic-style controls remain explicitly scoped, slider now uses palette accent. System mode adopts the Qt application palette. Fixed artwork overlays, branded SVG, categorical ratio/status colours, legacy statistics window and wallpaper on-screen notices are not fully migrated. Review refinements (folder-depth styling, animated sidebar toggles, filter, set header, playback/interval layout, display actions and source messages) follow after palette verification; Sources terminology updated. Tests cover live palette bindings, invalid inputs, preference reload, mock Core signal and disappearance, and fallback.

Appearance picker: self-contained hue/saturation wheel with pointer and keyboard input, brightness control, six existing swatches and optional hex field; draft preview uses the same native palette generator as Apply. Opening resets to persisted selection, Cancel/escape/outside dismissal never writes, and Apply remains the sole persistence action. No KDE-specific picker dependency or global palette mutation. Added QML pointer/keyboard and preview isolation tests. Remaining legacy colour migration and five-page review refinements remain separate.

Library review refinement: palette-derived folder-depth accents and root emphasis, explicit All wallpapers glyph/count, reusable sidebar toggle and clipped 180ms reveal (width resize remains immediate), persistent library sidebar open/width in existing catalogue preferences, and a compact single-choice filter menu with active indicator. Keep existing filter indices, predicates, programmatic resets, assignment-mode disablement, selection and folder navigation. Sets will reuse the sidebar controls in its own refinement. Added catalogue persistence and instantiated QML filter/sidebar interaction tests; desktop review pending.

Sets review refinement: shared animated sidebar toggle, independent saved Sets width/open state, New set remains available with sidebar collapsed. Saved wallpaper group management moves from the generic sidebar overflow to the multi-monitor heading menu (right-click or icon), sidebar context menu, and a fallback action if the category is absent or sidebar hidden. Set heading combines title, content count and management style; mixed-set/edit tabs and folder link/rescan controls remain available. Replace thumbnail label with small/large gallery glyphs and accessible value tooltip; existing palette-aware slider and artwork aspect-ratio logic unchanged. Added persistence independence and live sidebar/fallback interaction tests. CI and KDE review pending.

Sidebar placement follow-up from desktop review: shared inline heading toggle for Library and Sets, with a persistent 40px reopening rail at the same heading height. Library search remains centred, no sidebar rail in ungrouped view, saved width/open preferences and 180ms animation retained. Resize handles disappear on collapse; existing New set and saved-groups fallback remain accessible. Interaction tests updated to verify the inline toggle, reopening rail, and gallery expansion. CI and desktop verification pending.

Sets terminology follow-up: a scene is one coordinated wallpaper assignment across displays; a set is a collection of wallpapers and/or scenes. Rename user-facing wallpaper group / saved monitor row terminology to scenes in Sets, scene editor/gallery, Library actions, discovery, setup and compatible-scene playback descriptions. Retain catalogue keys, IDs, stored names, runtime rotation groups/arrangements and existing API. New set, Play set and Edit set share a responsive action row beside the title (below on narrower panes). Manage scenes remains accessible via the multi-monitor category and the set actions menu, including when the sidebar is collapsed or there is no set. Updated gallery interaction tests. CI and desktop verification pending.

Now Displaying review: compact Independent/Synchronised session views (inspection only), per-view remembered target, contextual arrangement actions, follow-window and legacy access retained. Current scene/wallpaper and elapsed/remaining time shown; clock-style editable HH:MM:SS fields and presets are drafts until Apply, with Cancel and target-switch protection. Queue retains history, reorder/drop, undo and actions; Reshuffle moved beside queue, rows numbered with semantic palette drag/hover surfaces. Existing transport glyphs and playback backend retained. Added tests for view-only switching, target memory, no-active-arrangement state and explicit interval apply/cancel. CI and KDE desktop review pending.

Now Displaying desktop review correction: eliminate redundant heading, compact session toolbar, combine scene title/source, devote more vertical space to artwork, use a compact clock with adjacent presets on wider panes, keep Apply/Cancel above the editor, widen queue and reserve name space with full-title tooltip. Short windows scroll instead of clipping controls. Regression fixture checks artwork size, readable queue and interval control visibility at 1150×620 and scrolling at shorter sizes. No playback engine changes. CI and desktop verification pending.

Displays review: monitor previews are the primary selector; right-click and the selected display's overflow button open a common Identify / Configure / Rename or Remember / Advanced details menu. Unpositioned connected outputs have fallback selection buttons; offline registrations remain listed. The embedded page removes duplicate Now Displaying navigation, while standalone advanced playback access remains. Display information is flattened into two responsive columns; geometry remains read-only. Added UI regression coverage for menu targeting, linked endpoint restrictions, unknown positions and offline registrations. CI and KDE desktop review pending.

Displays desktop review correction: centre the workspace at a maximum width of 920 px, scale the monitor preview using actual geometry and window height, show display count and resolutions directly in the arrangement, and group the selected display's six labelled facts under its name, nearby action menu and rotation status. Restore the visible Advanced details expander, sharing its state with the context menu. Preserve scroll access, offline registrations and existing actions. Exact aspect ratio retained; no hardware or playback changes. Added desktop-size layout regression coverage. CI and KDE review pending.

Appearance refinement after Displays desktop review: introduce shared accent-derived ambient, raised-surface and selection lighting roles; apply a restrained gradient to the main workspace, standalone management windows and Setup Wizard; enrich shared navigation and action surfaces. Add independently persisted Surface brightness and Accent intensity (0–100%, defaults 55/50) in all palette modes, with draft preview, Cancel, Apply and reset lighting. Existing colour wheel, hex, Core/system/custom selection and configure API retained. No playback or KDE theme writes. Native tests cover persistence, preview purity and contrast; QML tests cover draft/apply/cancel. Legacy advanced playback fixed colours still require the existing migration pass. CI and desktop verification pending.

Sources workspace desktop refinement (approved): centre the content at 920 px maximum, use bundled icon-only Add folder, Rescan and folder action controls with translated tooltips and accessible names, place scan status by each folder name, keep clickable wallpaper totals, aspect ratio bars, scan time and editable enabled/recursive flags. Remove the permanent removal disclaimer; explain non-destructive removal at the folder action itself. Successful saves clear after 4.5 seconds; errors persist. Pending changes use the shared appearance palette and standard buttons. Draft/apply/discard, legacy adoption, scanner and library filter behaviour retained. Added Sources QML layout and draft regression tests. CI and desktop review pending.

Setup Wizard interface review (approved): retain the seven-step draft/review/apply/recovery workflow, replace remaining fixed UI colours with shared palette roles, use bundled icons and icon-only folder/refresh actions, explain scenes, sets and synchronised arrangements using current terminology, preview discovered geometry with draft display names on Displays and Review, show human-readable intervals and offer Library/Sets/Now Displaying destinations only after successful completion. Existing Finish, Skip and failure recovery semantics retained. Direct linked-folder creation and explicit rotation-set selection remain separate functional work; this pass does not change the rotation algorithm or catalogue transaction. Added QML checks for controls, review preview and completion routing; CI and desktop review pending.

Wizard desktop inspection follow-up — approved work, batch 1: remove duplicate sidebar progress count; use selectable display arrangement with per-monitor Identify and one compact selected-display panel; hide crop explanation in configuration/review; fix refresh glyph and use locally stacked tooltips; reuse LibraryFoldersPage in a draft-only mode, including the same scanner statistics, per-folder ratios and wallpaper preview without persistence or navigation away; reuse ClockDurationEditor and place Keep current settings last (default retained); add neutral, expandable discovery examples. Existing catalogue transaction and completion/recovery unchanged in this batch. Remaining approved work: split discovery from draft manual scene/set and linked-folder management; explicit per-monitor/arrangement set and interval choices and mixed rotation; isolated review playback demo; successful Apply completes and returns to Library, with recovery retained for failures. No private character names or user-specific assets in shipped UI. CI and desktop verification pending.

Wizard batch 2a: separate Scene discovery from Scenes & Sets; introduce manual wallpaper selection from scanned library, named scene drafts, previews, duplicate/display/file validation and removal. These drafts share the existing native atomic scene transaction; navigation and cancellation do not persist them. The existing Complete screen remains temporarily until batch 4. Named set creation and linked-folder rules require extending the atomic catalogue transaction and are not implemented in this commit. Updated wizard regression checks for scene drafts, duplicate protection and shifted stages. CI pending.

Wizard batch 2b — create named sets from existing and draft scenes and/or individual reviewed wallpapers; optionally link an enabled recursive library source with explicit unique display tags. Existing files are recorded as seen, so only later arrivals are discovered automatically; existing scenes must be explicitly selected. Set and scene IDs are allocated and remapped together inside the existing locked setup transaction. Invalid references, stale files, changed catalogue and cancellation cannot partially save. Existing sets remain read-only in this wizard; full editing is in the main Sets workspace. Updated QML and native regression tests; CI pending. Rotation selection and the interactive final demo remain batches 3 and 4.

Wizard batch 3 — multiple disjoint independent or synchronised rotation choices, per-choice intervals using the existing clock editor, explicit compatible named sets (including newly staged sets), edit/remove actions and an expanded review summary. Unselected displays and saved arrangements are retained. Native handoff remaps draft collection IDs, guards each catalogue write and returns its committed snapshot for the next operation. An independent binding failure attempts to restore only its interval; a failed restoration is reported for renewed review. Existing source readiness checks remain, and folder-backed sets may require their normal asynchronous scanner after applying. New mixed rotation, duplicate-display, named set, snapshot and recovery tests added; CI pending. Review demo and final completion flow remain batch 4.

Wizard batch 4 — Review now previews actual available artwork on detected display geometry, with an isolated virtual timeline, independent and coordinated tracks, paused-session handling, play/pause, previous/next transition and 1×/10×/60× speeds. It copies available playback snapshots and reviewed source/scene membership without calling live playback commands. The sample order is illustrative, not a prediction of future shuffle; unscanned external folder-backed artwork may be absent. Seven normal stages; successful Apply records completion, closes and returns to Library with a temporary notice. Internal recovery remains for incomplete handoff or failed completion persistence. Updated regression coverage for isolated preview advancement, atomic scenes, mixed clocks, automatic Library navigation and recovery. CI pending; full desktop visual acceptance remains outstanding.

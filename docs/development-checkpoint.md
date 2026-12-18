# Development checkpoint — Arcane Wallpaper

Agreed product requirements live in [design-decisions.md](design-decisions.md). Consult and update that specification when changing the interface or behaviour.

- Stable main: `c777e17`, [v1.6.1](https://github.com/TheArcaneProject/arcane-wallpaper/releases/tag/v1.6.1), [CI #54](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/48151791298) passed.
- Active branch: `feature/advanced-collection-playback`. Sequence foundation `b89328c` passed CI #52.
- Verified sequence persistence/editor commit `f80191d`, CI #56 passed. Desktop testing completed; reported usability concerns were tiny thumbnails and a blocking modal sequence editor. No detailed pass/fail checklist returned.
- Inline editor `5ed0f1b` passed CI #57; user indicated approval. Detailed retest checklist was not submitted.
- Independent sequential playback `1a68af9`: CI #58 passed; desktop acceptance reported 62/62 passed (2026-12-11). Accepted on real Plasma hardware, including temporary queue edits, persistence, membership changes, automatic rotation and display isolation.
- Collection UI refinements `c39d3a3`: CI #60 passed; user confirmed all six desktop checks passed. Additive Shift-click ranges, ordered/numbered gallery, permanent drag/drop and Save left of Discard accepted. No playback engine changes.
- CI maintenance `90e6dab`: checkout updated; CI #61 passed.
- Synchronised sequence runtime `eb1a738`: CI #63 passed. Desktop validation pending.
- Direct synchronised collection switching `c1510f2`: CI #64 passed. Desktop acceptance remains incomplete; user identified major organisational usability issues during testing.
- Unified Sets workspace foundation `a5f07f6`: [CI #65](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/48690099556) passed; desktop acceptance 12/12 passed (2026-12-11). Single/Multi-Monitor navigation, classification including mixed records, set creation/context actions, transitional monitor-row editor, existing playback/assignments and editor controls verified. No runtime/data changes. Synchronised playback and direct switching still require their own combined desktop acceptance.
- Atomic monitor-matrix foundation 82a3a41 passed CI.
- Folder import and inline monitor grid added on the feature branch. On Berzerker, the Duo folder produced 10 complete pairs from 20 images using existing saved mappings. User confirmed playback, next/previous, 10-second rotation, pause/resume, independent switching, return to Duos and Plasma restart persistence. Fresh detection, manual edits and direct switching between different synchronised sets still need desktop checks.
- Switch to independent playback from Sets (850f37e) passed CI #71. User confirmed the switch worked on Berzerker. Full synchronised acceptance remains separate.
- Set deletion now reviews active and inactive arrangements and independent display bindings before detaching and deleting together. User reported provisional desktop success.
- Mode-aware New set, sidebar creation and direct Play added. Desktop retest pending for the new shortcuts.
- Next: direct Library-to-set creation, monitor layout, duplication/spanning and rendering options. Finish synchronised acceptance and regression testing before release. See [Sets redesign](sets-workspace-redesign.md).
- Design and deferred concepts: [advanced collection playback](advanced-collection-playback.md).
- Preserve existing catalogue records, display identities, pause state and session history. No unrelated Arcane changes.

## v1.7.0 final release verification — 14 December 2026

- Candidate implementation: `28435dc`; [CI #120](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/49223540392) passed all 15 native/QML CTest suites and all 14 JavaScript test files. Review demo layout and clock regressions are included. CI does not install or test the live Plasma desktop.
- User approved proceeding after the Review demonstration correction. Treat this as scoped visual acceptance, not a detailed report of every release smoke check.
- Stable main remains `c777e17` (v1.6.1); candidate was 66 commits ahead and zero behind before this documentation update. No version bump, merge or release publication yet.
- Final desktop smoke gate: verify existing settings and artwork remain intact; independent and synchronised playback (including direct set switching, queue and pause state); wizard Review controls, Cancel and explicit Apply returning to Library; Plasma restart and state restoration. Test with disposable selections or a backup of configuration. Record actual results and any untested combinations before promotion.
- After acceptance: prepare v1.7.0 metadata, changelog and release notes, verify candidate CI, consolidate onto main, verify main CI, then publish the tagged release. Animated wallpapers and other new features are deferred.

### Desktop acceptance — completed 14 December 2026

Maintainer explicitly confirmed all seven final smoke checks passed: existing wallpapers/settings, independent rotation, synchronised rotation and direct set switching, playback controls and queue editing, wizard Review demonstration, successful Apply returning to Library, and playback state restoration after Plasma restart. This supersedes the pending seven-check gate above; it does not establish separate fresh-install, Cancel or every failure-mode check. Release metadata and documentation only follow this acceptance. No new feature changes.

## Current pre-release gates — 17 December 2026

Active development branch: `perf/persistent-preview-cache`. Configuration backup feature at `1544ec8`: automated tests #288 and performance comparison #63 passed. Berzerker export contents inspected; actual import/restore and recovery archive acceptance remain outstanding. The earlier v1.7.0 acceptance above does not cover this newer development branch.

- [ ] Eliminate orphaned (ghost) playback session records before final release. The real Berzerker export contains independent playback sessions referencing deleted collection IDs. Audit both independent per-display sessions and synchronised runtime sessions. Remove records only for definitively deleted catalogue entities; retain valid inactive sessions, folder sessions, disconnected-display state and legitimate history. Preserve active queues, pause state, preferences and ordering. Implement safe cleanup on deletion and reconciliation of previously orphaned records, with regression coverage including restart and backup export/import. Verify on a disposable fixture and Berzerker; never edit artwork files.
- [ ] Backup acceptance requires three separate gates: export creation, inspection of actual exported contents (completeness and referential integrity), and restoration with comparison against the original saved configuration. Check automatic recovery backup and failure/cancellation behaviour. A successfully created file alone is insufficient.
- [ ] Complete wizard review and fresh setup acceptance; Site B clean-install/upgrade checks; final desktop regression and performance verification before release approval.

## Final candidate preparation — 18 December 2026

The active branch is `perf/persistent-preview-cache`; public stable release remains v1.7.0.
The maintainer confirmed display naming 3/3, SMB recovery 4/4, configuration restoration
6/6, Site C clean-install acceptance 10/10 and the Plasma settings gateway 4/4.
Missing artwork was excluded from rotation and recovered when returned.
The physical monitor preview-order correction at `ee7240e` passed main CI #324 and
performance #99, and the maintainer confirmed the desktop order with a screenshot.

The photoshoot is complete. See [screenshots](screenshots.md) and the
[v1.8.0 release notes](release-1.8.0.md). The original Sources screenshots containing
a personal path and the incorrect preview-order capture are excluded. The sequence editor capture also showed a false availability warning on spaced filenames; the readable URL comparison was corrected in `c18d266`.
These are scoped acceptance records, not a claim that all older outstanding
checklists were independently rerun. The maintainer subsequently confirmed the final four display-order checks passed,
including saved order after reopening. The corrected screenshot is withheld from
public documentation because it contains partial personal paths. Main CI #326 and
performance #101 passed on `c18d266`. On 18 December 2026 the maintainer explicitly
authorised v1.8.0 promotion and publication. Release metadata and documentation
are finalised ahead of promotion; no additional desktop retest is needed for these
non-runtime edits.

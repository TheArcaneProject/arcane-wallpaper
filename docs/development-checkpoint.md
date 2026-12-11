# Development checkpoint — Arcane Wallpaper

- Stable main: `c777e17`, [v1.6.1](https://github.com/TheArcaneProject/arcane-wallpaper/releases/tag/v1.6.1), [CI #54](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/48151791298) passed.
- Active branch: `feature/advanced-collection-playback`. Sequence foundation `b89328c` passed CI #52.
- Verified sequence persistence/editor commit `f80191d`, CI #56 passed. Desktop testing completed; reported usability concerns were tiny thumbnails and a blocking modal sequence editor. No detailed pass/fail checklist returned.
- Inline editor `5ed0f1b` passed CI #57; user indicated approval. Detailed retest checklist was not submitted.
- Independent sequential playback `1a68af9`: CI #58 passed; desktop acceptance reported 62/62 passed (2026-12-11). Accepted on real Plasma hardware, including temporary queue edits, persistence, membership changes, automatic rotation and display isolation.
- Next: collection UI refinement (Shift-click range selection in Add wallpapers; gallery respects saved sequence with numbering; permanent sequence drag/drop retaining move controls; Save left of Discard). Then synchronised set ordering and direct synchronised collection switching without disabling the group. Image fitting options are a separate rendering increment; preserve Fill default. See acceptance notes below in design document.
- Design and deferred concepts: [advanced collection playback](advanced-collection-playback.md).
- Preserve existing catalogue records, display identities, pause state and session history. No unrelated Arcane changes.

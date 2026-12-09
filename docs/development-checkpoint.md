# Development checkpoint — Arcane Wallpaper

- Stable main: `c777e17`, [v1.6.1](https://github.com/TheArcaneProject/arcane-wallpaper/releases/tag/v1.6.1), [CI #54](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/48151791298) passed.
- Active branch: `feature/advanced-collection-playback`. Sequence foundation `b89328c` passed CI #52.
- Verified sequence persistence/editor commit `f80191d`, CI #56 passed. Desktop testing completed; reported usability concerns were tiny thumbnails and a blocking modal sequence editor. No detailed pass/fail checklist returned.
- Inline editor `5ed0f1b` passed CI #57; user indicated approval. Detailed retest checklist was not submitted.
- Current increment: independent custom/filename rotation, persisted temporary remainder, deterministic wrap, explicit selection anchors, shuffle fallback and native URL mapping. CI pending; group playback unchanged.
- Next: CI and real Plasma playback acceptance (including pause/restart, queue editing and mode transitions), then synchronised set ordering. No drag/drop or multiple collections yet.
- Design and deferred concepts: [advanced collection playback](advanced-collection-playback.md).
- Preserve existing catalogue records, display identities, pause state and session history. No unrelated Arcane changes.

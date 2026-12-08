# Development checkpoint — Arcane Wallpaper

- Stable main: `c777e17`, [v1.6.1](https://github.com/TheArcaneProject/arcane-wallpaper/releases/tag/v1.6.1), [CI #54](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/48151791298) passed.
- Active branch: `feature/advanced-collection-playback`. Sequence foundation `b89328c` passed CI #52.
- Current increment: merge stable v1.6.1 into the feature branch; optional saved collection sequence settings and editor with atomic Save/Discard and native regressions. CI pending. Live rotation unchanged; do not represent the order editor as working sequential playback yet.
- Next: verify CI and desktop persistence, then integrate independent sequential playback. Keep group order, mixed monitor filtering and multiple collections separate increments.
- Design and deferred concepts: [advanced collection playback](advanced-collection-playback.md).
- Preserve existing catalogue records, display identities, pause state and session history. No unrelated Arcane changes.

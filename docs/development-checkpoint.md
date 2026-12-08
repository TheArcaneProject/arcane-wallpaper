# Development checkpoint — Arcane Wallpaper

Update this file at each verified development checkpoint. Read it first when resuming in a new chat. Confirm current remote HEAD and CI before editing; the verified baseline below is not necessarily HEAD.

- Active branch: `fix/library-details-tooltip` (v1.6.1 maintenance candidate).
- Stable main baseline: `065ac8b`, public [v1.6.0 release](https://github.com/TheArcaneProject/arcane-wallpaper/releases/tag/v1.6.0), CI #46 passed.
- Last verified implementation: `d80b5aa`; main [CI #45](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47961120556) and user local regression passed.
- Current increment: replace style-dependent HTML library metadata tooltip with aligned plain-text QML labels and wrapping folder paths. QML regression added. CI pending.
- Wizard stages: Welcome, Displays, Sources, Companion sets, Playback, Review and results. Draft stages do not persist; Apply is explicit.
- Next: verify maintenance CI and real Plasma tooltip appearance before merging.
- Later: publish a patch release after acceptance. AUR packaging deferred.
- Development rule: preserve existing settings and IDs, make explicit choices, do not dismantle existing playback groups, and test before merge. Keep unrelated Arcane changes out of scope.

Design and detailed history: [setup-wizard.md](setup-wizard.md).

- Isolated presentation refinement: replace central play/pause glyphs with circular rotation arrows (active violet) and a slashed rotation glyph (muted plum). State colours, accessible action text and both glyph states have regression coverage. No timer or command changes. CI #32 passed; desktop verification pending; stable main unchanged.

# Development checkpoint — Arcane Wallpaper

Update this file at each verified development checkpoint. Read it first when resuming in a new chat. Confirm current remote HEAD and CI before editing; the verified baseline below is not necessarily HEAD.

- Active branch: `main` (v1.6.0; feature/setup-wizard preserved).
- Stable main baseline: `a83bf07` (v1.5.0 preparation; release/tag outstanding).
- Last verified implementation: `d80b5aa`; main [CI #45](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47961120556) and user local regression passed.
- Current increment: public-release README, MIT licence and changelog; documentation only. Repository remains private pending full history/log audit.
- Wizard stages: Welcome, Displays, Sources, Companion sets, Playback, Review and results. Draft stages do not persist; Apply is explicit.
- Next: finish publication audit and verify documentation commit CI. No feature changes.
- Later: create v1.6.0 tag/release and change visibility only once audit is clear. No public release yet.
- Development rule: preserve existing settings and IDs, make explicit choices, do not dismantle existing playback groups, and test before merge. Keep unrelated Arcane changes out of scope.

Design and detailed history: [setup-wizard.md](setup-wizard.md).

- Isolated presentation refinement: replace central play/pause glyphs with circular rotation arrows (active violet) and a slashed rotation glyph (muted plum). State colours, accessible action text and both glyph states have regression coverage. No timer or command changes. CI #32 passed; desktop verification pending; stable main unchanged.

# Development checkpoint — Arcane Wallpaper

Update this file at each verified development checkpoint. Read it first when resuming in a new chat. Confirm current remote HEAD and CI before editing; the verified baseline below is not necessarily HEAD.

- Active branch: `feature/setup-wizard`.
- Stable main baseline: `a83bf07` (v1.5.0 preparation; release/tag outstanding).
- Last verified commit: `eb559c3`; [CI #43 passed](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47958779286), all 13 CTest suites and configured JavaScript tests.
- Current increment: v1.6.0 release candidate, metadata and documentation only. User accepted updated wizard on real Plasma and confirmed Apply works on 8 December 2026. Feature freeze. Candidate CI pending.
- Wizard stages: Welcome, Displays, Sources, Companion sets, Playback, Review and results. Draft stages do not persist; Apply is explicit.
- Next: verify release candidate CI and final local regression/smoke checks; confirm main ancestry, then fast-forward main and verify main CI.
- Later: tag and publish v1.6.0 after main validation. Publication not yet performed.
- Development rule: preserve existing settings and IDs, make explicit choices, do not dismantle existing playback groups, and test before merge. Keep unrelated Arcane changes out of scope.

Design and detailed history: [setup-wizard.md](setup-wizard.md).

- Isolated presentation refinement: replace central play/pause glyphs with circular rotation arrows (active violet) and a slashed rotation glyph (muted plum). State colours, accessible action text and both glyph states have regression coverage. No timer or command changes. CI #32 passed; desktop verification pending; stable main unchanged.

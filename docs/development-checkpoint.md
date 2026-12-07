# Development checkpoint — Arcane Wallpaper

Update this file at each verified development checkpoint. Read it first when resuming in a new chat. Confirm current remote HEAD and CI before editing; the verified baseline below is not necessarily HEAD.

- Active branch: `feature/setup-wizard`.
- Stable main baseline: `a83bf07` (v1.5.0 preparation; release/tag outstanding).
- Last verified commit: `faeda4a`; [CI #37 passed](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47947833422).
- Current increment: optional first-run Library invitation and explicit Skip/Finish persistence; CI pending.
- Wizard stages: Welcome, Displays, Sources, Companion sets, Playback, Review and results. Draft stages do not persist; Apply is explicit.
- Next: expanded live endpoint integration tests and visual/accessibility polish, then consolidated real Plasma smoke test.
- Later: release preparation; no version bump or merge until verified.
- Development rule: preserve existing settings and IDs, make explicit choices, do not dismantle existing playback groups, and test before merge. Keep unrelated Arcane changes out of scope.

Design and detailed history: [setup-wizard.md](setup-wizard.md).

- Isolated presentation refinement: replace central play/pause glyphs with circular rotation arrows (active violet) and a slashed rotation glyph (muted plum). State colours, accessible action text and both glyph states have regression coverage. No timer or command changes. CI #32 passed; desktop verification pending; stable main unchanged.

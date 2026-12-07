# Development checkpoint — Arcane Wallpaper

Update this file at each verified development checkpoint. Read it first when resuming in a new chat. Confirm current remote HEAD and CI before editing; the verified baseline below is not necessarily HEAD.

- Active branch: `feature/setup-wizard`.
- Stable main baseline: `a83bf07` (v1.5.0 preparation; release/tag outstanding).
- Last verified commit: `a054f88`; [CI #31 passed](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47939016400).
- Current increment: native QML Apply bridge with synchronous final approval guard and cancellation tests; Covered by passing CI #31. No wizard Apply action or live changes.
- Wizard draft stages: Welcome, Displays, Sources, Companion sets, Playback, Review and preview completion. All are non-persisting.
- Next: integrate wizard final live guards with the native bridge; build playback handoff and recovery, then enable Apply. Keep user-facing Apply disabled until ready.
- Later: first-run/skip/completion integration, accessibility and desktop smoke test; no version bump or merge until verified.
- Development rule: preserve existing settings and IDs, make explicit choices, do not dismantle existing playback groups, and test before merge. Keep unrelated Arcane changes out of scope.

Design and detailed history: [setup-wizard.md](setup-wizard.md).

- Isolated presentation refinement: replace central play/pause glyphs with circular rotation arrows (active violet) and a slashed rotation glyph (muted plum). State colours, accessible action text and both glyph states have regression coverage. No timer or command changes. CI and desktop verification pending; stable main unchanged.

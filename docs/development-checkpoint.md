# Development checkpoint — Arcane Wallpaper

Update this file at each verified development checkpoint. Read it first when resuming in a new chat. Confirm current remote HEAD and CI before editing; the verified baseline below is not necessarily HEAD.

- Active branch: `feature/setup-wizard`.
- Stable main baseline: `a83bf07` (v1.5.0 preparation; release/tag outstanding).
- Last verified commit: `e750dcd`; [CI #24 passed](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47925300242).
- Current increment: native atomic rename/source edit transaction plus regression tests; CI pending verification. No QML Apply or live configuration changes.
- Wizard draft stages: Welcome, Displays, Sources, Companion sets, Playback, Review and preview completion. All are non-persisting.
- Next: extend the transaction to freshly validated new display registrations with temporary-to-persistent ID mapping, then approved companion sets within the same commit boundary. Keep Apply disabled until full catalogue validation and playback recovery are ready.
- Later: first-run/skip/completion integration, accessibility and desktop smoke test; no version bump or merge until verified.
- Development rule: preserve existing settings and IDs, make explicit choices, do not dismantle existing playback groups, and test before merge. Keep unrelated Arcane changes out of scope.

Design and detailed history: [setup-wizard.md](setup-wizard.md).

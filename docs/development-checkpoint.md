# Development checkpoint — Arcane Wallpaper

Update this file at each verified development checkpoint. Read it first when resuming in a new chat. Confirm current remote HEAD and CI before editing; the verified baseline below is not necessarily HEAD.

- Active branch: `feature/setup-wizard`.
- Stable main baseline: `a83bf07` (v1.5.0 preparation; release/tag outstanding).
- Last verified commit: `aee47a8`; [CI passed](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47927932478).
- Current increment: native atomic display registration and temporary-to-persistent ID mapping, with regression tests; CI pending. No QML Apply or live changes.
- Wizard draft stages: Welcome, Displays, Sources, Companion sets, Playback, Review and preview completion. All are non-persisting.
- Next: integrate approved companion sets into the same transaction and remap their draft display IDs. Then build fresh-screen Apply controller, review integration and playback recovery; keep Apply disabled until ready.
- Later: first-run/skip/completion integration, accessibility and desktop smoke test; no version bump or merge until verified.
- Development rule: preserve existing settings and IDs, make explicit choices, do not dismantle existing playback groups, and test before merge. Keep unrelated Arcane changes out of scope.

Design and detailed history: [setup-wizard.md](setup-wizard.md).

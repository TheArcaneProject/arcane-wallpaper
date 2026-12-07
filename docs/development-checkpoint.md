# Development checkpoint — Arcane Wallpaper

Update this file at each verified development checkpoint. Read it first when resuming in a new chat. Confirm current remote HEAD and CI before editing; the verified baseline below is not necessarily HEAD.

- Active branch: `feature/setup-wizard`.
- Stable main baseline: `a83bf07` (v1.5.0 preparation; release/tag outstanding).
- Last verified commit: `9902c92`; [CI #27 passed](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47929711744).
- Current increment: native Apply controller with async source revalidation, fresh screen identities and cancellation; CI pending. No QML Apply or live changes.
- Wizard draft stages: Welcome, Displays, Sources, Companion sets, Playback, Review and preview completion. All are non-persisting.
- Next: QML review snapshot and controller integration, including live endpoint eligibility and legacy-source conflict checks; then explicit playback handoff and recovery. Keep Apply disabled until ready.
- Later: first-run/skip/completion integration, accessibility and desktop smoke test; no version bump or merge until verified.
- Development rule: preserve existing settings and IDs, make explicit choices, do not dismantle existing playback groups, and test before merge. Keep unrelated Arcane changes out of scope.

Design and detailed history: [setup-wizard.md](setup-wizard.md).

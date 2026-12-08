# Arcane Wallpaper Engine — v1.6.1

Maintenance release candidate prepared 8 December 2026. Tested implementation: `dcbc3a4`.

## Changes

- Wallpaper details use structured plain-text labels rather than style-dependent HTML tables. Long paths wrap and fields remain aligned.
- Unusual aspect ratios are displayed as readable categories with decimal ratios; original dimensions and underlying ratio categorisation remain unchanged.
- Explicitly selected wallpaper set drafts can suggest display assignments with a balanced 10% estimated crop limit. Users can choose 5%, 10% or 20% and request suggestions for missing slots without replacing existing members.
- Set editor shows centred aspect-fill previews and estimated crop percentage when dimensions are known. Manual selection remains possible and automatic bulk discovery retains its stricter matching policy.

No native code, catalogue schema or rotation engine changes. No original artwork is modified. Permanent collection ordering and multiple collection playback are separate development work.

## Validation

[CI #50](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/48121417385) passed. The user accepted the maintenance interface on their existing Plasma desktop. Detailed coverage of every crop tolerance, display layout and Qt style was not independently confirmed. Candidate and main CI pending.

## Upgrade from v1.6.0

From an existing repository checkout, after the release is merged to main:

```sh
git fetch origin &&
git switch main &&
git pull --ff-only &&
kpackagetool6 --type Plasma/Wallpaper --upgrade "$PWD" &&
systemctl --user restart plasma-plasmashell.service
```

No native rebuild needed if the v1.6.0 native module is already installed. Fresh installations should follow the README.

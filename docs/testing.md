# Automated testing

From the repository root run:

```sh
bash scripts/test-all.sh
```

The runner configures a dedicated build/tests directory, compiles native code, runs every CTest test (including Qt Quick Test), then every JavaScript test. It requires CMake, a C++ compiler, Qt 6 base/declarative development files, Node.js and a working Qt offscreen platform plugin. On Arch the Qt Quick Test library is part of qt6-declarative. KScreen is optional in the build but included in CI. ARCANE_TEST_BUILD_DIR, ARCANE_TEST_JOBS and ARCANE_QML_INSTALL_DIR may be overridden. No sudo, installation, Plasma restart or real wallpaper folder is needed.

The QML runner stages the newly built native module in a build-local import directory, sets temporary XDG config/data/cache paths before creating the Qt application, checks the actual catalogue location, and generates fixture images under the temporary directory. The BulkCompanionDialog uses the actual native catalogue, scanner and metadata index, with a fake engine providing two registered display IDs. It tests actual buttons as well as dialog functions and persisted catalogue state. The fake engine is not Plasma; playback integration, real display detection, monitor disconnects, desktop appearance and shell-level context menus are not covered. Existing unit tests supplement these checks.

GitHub Actions runs the same command in an Arch Linux container on pushes and pull requests. Initial CI run [#1](https://github.com/TheArcaneProject/arcane-wallpaper/actions/runs/47901000520) passed on 7 December 2026 (commit `95bc608`): 11 native suites, 1 Qt Quick suite and 9 JavaScript test files. The run was triggered by a developer's authenticated Git push updating draft PR #1. Connector-created commits have not yet been demonstrated to trigger CI automatically; check the run for the exact commit before treating it as verified. Do not mark the bulk-companion milestone fully verified until automated results and any remaining desktop-only checks are recorded. Avoid manual testing of already-covered deterministic behaviour after each commit.

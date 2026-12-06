# Persistent wallpaper catalogue (foundation)

The native WallpaperCatalogue QML type stores a versioned JSON catalogue in `$XDG_CONFIG_HOME/arcane/wallpaper-library.json` (normally `~/.config/arcane/wallpaper-library.json`). No file is created merely by reading a missing catalogue. The UI and playback do not consume this data yet.

Schema v1:
- displays: UUID keyed records with label, connector and optional hardwareKey. Physical identity discovery and disambiguation are future work; these values are supplied by the caller, not guessed.
- assignments: fully encoded absolute local image URL mapped to explicit eligible display UUIDs. An empty selection clears the override. No renaming, moving or writing original images.
- sets: UUID keyed named records with display UUID to image URL membership. Two or more displays, arbitrary size. Membership independent of solo assignment; changing an assignment does not destroy a set.
- setupCompleted: global explicit wizard completion/skip flag. Existing installations are not yet migrated and no wizard launches in this stage.

Storage: each mutation locks, reloads the latest file, validates input and the full document and commits via QSaveFile with no direct-write fallback. Invalid JSON and unknown schemas are rejected and left untouched. Readers get a snapshot; reload explicitly before using a snapshot from another instance. No automatic watcher, hardware detection, move recovery or migration is implemented yet. File references may be missing (e.g. disconnected storage), so validation does not require the image to exist. Only local absolute paths are accepted. Original files are never changed.

Native API: createDisplay/updateDisplay, assign/assignMany, saveSet/removeSet, setSetupCompleted, reload; data and error properties. New sets and displays receive generated UUIDs. Unknown IDs are rejected. No automatic deletion of display registrations or images.

Test via the existing CMake/CTest build; the catalogue test uses a temporary directory. Includes multiple writers, four displays, bulk atomicity, set membership, persistence, lock contention and corrupt/unknown format preservation.

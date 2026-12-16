# Workspace final polish

The normal-mode workspace now describes playback by set and display, reserving group names and renaming for Expert Mode. Display source and scene names are separate native fields, not split from translated strings. Gallery fitting considers both width and height; editing zoom is unchanged. Compact duration presets use their measured text width and padding. Sources and Displays use bounded responsive typography while preserving their existing arrangements.

## KDE application identity

Arcane is hosted by plasmashell. A window icon alone can be overridden by Plasma's task-manager desktop-file association. On supported Qt Wayland builds, the workspace uses its own xdg_toplevel app ID (`org.arcane.wallpaper`) after creation, including after surface recreation. The desktop entry and hicolor icon are installed by CMake. Its hidden launch entry calls the live wallpaper's session D-Bus endpoint and routes to one instance, preferring the most recently used instance. It does not change the host application's icon, desktop file or name. No compositor rules are modified.

Build dependencies for the native Wayland association: Qt GuiPrivate headers, wayland-client, wayland-scanner, wayland-protocols and pkg-config. On Arch, install `qt6-base wayland wayland-protocols` (plus existing dependencies). CMake reports whether the association is enabled. CI requires this path to compile; other builds retain the per-window icon fallback.

## Desktop acceptance

- At normal and maximised sizes, check larger Sets previews, complete scene names and all five duration labels; seek and playback still operate.
- In normal mode verify set names and display descriptions, and in Expert Mode verify internal group identity remains available.
- Resize Sources and Displays between normal and maximised; check source controls, monitor proportions and summary readability.
- On KDE Wayland, open Arcane, inspect the task-manager icon, minimise/restore and close/reopen. The desktop entry should map to Arcane rather than Plasma. Verify that other Plasma windows are unchanged. Actual compositor association requires desktop testing; the headless test verifies the D-Bus routing and compile path, not KWin behaviour.

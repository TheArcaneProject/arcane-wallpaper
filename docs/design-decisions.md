# Arcane Wallpaper Engine — living design decisions

This is the agreed product specification, not a changelog or a claim that every
requirement is already implemented. Read the relevant section before changing
a component. Preserve existing decisions unless a change is explicitly agreed.
Update this document and regression coverage in the same development batch as
an agreed design change. Automated tests do not replace desktop acceptance.

## Shared design

- Artwork comes first. Use the Arcane palette and reliable Arcane glyphs; retain
  fallback styling without Arcane Core. Avoid duplicate labels and controls.
- Use the approved moonlit-mountain Wallpaper Engine emblem and silver serif
  wordmark. Keep the Arcane Project celestial A distinct from the Wallpaper
  Engine icon. Preserve original illustrated SVG masters; use faithful
  pre-rendered PNGs for frequently displayed interface and desktop icons.
  Keep the existing application identity `org.arcane.wallpaper`. The workspace
  window uses the bundled approved icon directly rather than a potentially
  stale theme override; preserve the Wayland app ID for desktop/taskbar identity.
- Keep Library, Sets, Now Displaying, Displays and Sources terminology.
- Artwork previews share the Library's structured plain-text tooltip and
  information model (resolution, aspect ratio, format, file size, display
  recommendations, applicable relationships and readable folder names).
  Never expose raw encoded file URLs in artwork hover text. Load metadata and
  tooltip content lazily on hover; suppress while dragging or scrolling.
  For covered artwork use the actual input surface's hover coordinates, so
  assigned scene images and single-monitor set previews also show details.
- Essential controls are available in normal mode; Expert Mode exposes advanced
  options only. Preserve selection, keyboard access, hover help and resize
  behaviour. A collapsed sidebar must be reopenable without changing selection.
- Do not remove functionality or modify user configurations merely to simplify
  layout. Persist preferences and preserve them on upgrade and Plasma restart.

## Library

- Browse the complete enabled source library, with recursive parent-folder
  selection. Folder expansion and selection are distinct.
- Keep search/filter controls consistent, previews responsive at every zoom
  level, full-size artwork preview and Ctrl+scroll zoom.
- Support single, Ctrl/Shift and drag-box selection, Ctrl+A and Escape to clear.
  Drag-box selection starts anywhere in the gallery viewport, including on
  artwork or empty space; ordinary clicks, wheel/zoom and right clicks remain
  distinct. The gallery owns the mouse grab and must never move the window.
  Right-click on a selected image retains the current multi-selection.
- Creating a new set from Library closes a clean existing editor automatically.
  Snapshot the requested artwork/folder and offer Save, Discard or Cancel for
  genuine unsaved changes. Never silently return to an unrelated old set.
- Closing the workspace checks every loaded set/scene draft, even on a hidden
  tab or in quick-add review. Offer Save, Discard or Cancel. A failed save
  must keep the editor and its error available; cancelling close preserves
  the draft and selection. Clean editors close without a prompt.
- Right-click **Add to Set** lists existing Single Monitor and Multi-Monitor
  sets. Single-monitor additions save directly; stay in Library and preserve
  selection, scroll and zoom. Deduplicate canonical image membership, restore
  explicit exclusions when re-adding and append to custom order without
  reordering existing entries. Keep linked-folder membership intact.
- Multi-monitor additions open a focused companion/display review for the
  selected set; save only complete scenes, preserve existing rows, display
  membership and saved order, never start playback just by adding. Cancel
  leaves the saved set unchanged. Creation and full editing remain available.

## Configuration backup and restore

- Sources footer, bottom-left: compact accessible Export Configuration and
  Import Configuration glyph buttons, separate from the settings cog.
- Export all saved Arcane configuration: catalogue, sources, display identities,
  assignments, sets/order, preferences, wizard status, playback sessions and
  Arcane-specific Plasma containment groups. No images or cache.
- Validate a selected archive and show its summary before replacement. Preserve
  other Plasma settings. Refuse incompatible machines or containment layouts;
  migration is separate work. Require clean drafts. Restore offline via the
  systemd user service, with an automatic recovery archive before any writes,
  rollback on write failure, and a result on Sources after Plasma restarts.

## Sets

- One unified workspace, with Single Monitor and Multi-Monitor categories.
  Mixed legacy records remain visible in the applicable categories; classification
  must never migrate or discard membership.
- The set context menu supports play, edit, rename and delete; deletion never
  deletes the original wallpaper files. Preserve existing assignments.
- Use **Display Order** with compact icon-only themed Shuffle, Custom Order
  and Filename Order choices. Use distinct glyphs, a clear accent-highlighted
  selected state, named explanatory tooltips and accessible radio semantics.
  Preserve keyboard interaction and allow wrapping on narrow layouts.
  Put artwork-add actions above the gallery, zoom beside the gallery toolbar,
  and Display Order below the gallery with the save/close area. Use compact
  illustrated add-artwork buttons with descriptive tooltips. Keep manual
  empty-scene creation in the scene gallery/unmatched artwork context menu
  (Add Empty Scene), not as a permanent toolbar button. Provide keyboard
  context-menu access and explain it when automatic matching finds no scenes.
  Disable order selection until at least two complete scenes or wallpapers
  can be ordered; retain the selected mode when disabled. Quick append
  never changes the saved order mode.
  Custom and Filename are sequential; filename order is natural
  numeric/alphabetical (scene name for multi-monitor). Custom order is editable
  using drag-and-drop and accessible move controls. Saved order remains intact
  across playback cycles and restart.
- Multi-monitor review uses proportionate display columns, clear assignment
  feedback, readable scene previews and useful zoom. No incomplete new scene
  is silently saved. File naming conventions are optional.

## Now Displaying

- Large current artwork previews retain each monitor's aspect ratio; the Up
  Next / History sidebar is collapsible and resizable. Keep queue edits
  temporary and distinct from permanent saved set order.
- Place the playback mode and sequence position **above the progress bar on
  the left**, with the remaining-time countdown on the right. No redundant
  Rotating or elapsed-time label. Keep meaningful paused/offline/waiting status.
- Use **Sequential Playback — Image n of N** for independent playback and
  **Sequential Playback — Scene n of N** for synchronised playback. Position
  is the current item's ordinal in the eligible saved sequence, not queue or
  history length. Temporary queue edits do not renumber the saved sequence.
  Shuffled playback has no fixed sequence counter.
- Keep the clickable progress bar and diamond seek handle. Beneath it: interval
  editor/presets left, previous/play-pause/next geometrically centred within
  the artwork pane, playback-order selector right. At narrow widths the
  transport stays centred on its own row; side groups wrap without overlap.
- Preserve previous/next keyboard navigation, pause/resume, interval editing,
  autosave, queue editing/undo, and session inspection. Reshuffle is disabled
  for sequential playback; the next cycle begins with the first saved entry.
- Protect the visible layout with geometry tests at multiple widths, not only
  tests for whether controls exist or can be clicked.

## Displays and Sources

- Use actual display identities and configured names; show relative screen
  proportions and offer Identify, Configure and Rename from the display context
  menu. Retain offline registrations and assignments.
- Enabled sources contribute all their eligible images to the library. Preserve
  source configuration, recursive folders and original files.

## Setup Wizard

- One purpose per page, plain English, examples where useful. Adapt to actual
  monitor count; do not force multi-monitor concepts on single-display users.
- Let users identify/name monitors. Explain independent and synchronised
  playback separately from optional filename conventions and demonstrate
  assignment within the application.
- Use the same interval controls and interactions as Now Displaying. Preserve
  existing settings by default during reconfiguration.
- Final review is clear and transactional; cancel/recovery do not change saved
  configuration. Finish opens Library, without additional destination choices.
- Review the complete flow and wording before release; test a clean install
  and an established configuration separately.

## Performance and release acceptance

- Preserve persistent preview caching, responsive zoom/scroll, bounded decoded
  memory and smooth artwork transitions. Compare performance against a
  measured baseline rather than assuming an improvement.
- Preserve playback state, saved sets, folders, assignments and configuration
  on update and restart. Test disconnected displays and unavailable sources.
- Both automated workflows must pass, followed by relevant Berzerker and
  Site B desktop acceptance. Do not mark an untested interaction as passed.

## First-run wizard overhaul — agreed 17 December 2026

This specification supersedes the earlier seven-step presentation. Implementation and desktop acceptance are separate gates; do not mark an item complete just because it is documented.

- Welcome: “Choose your wallpaper source folders, then decide how you wish to display your wallpapers across your monitors.” Adapt singular-monitor wording. Remove redundant preservation sentence; Sources precedes Displays in the route and welcome feature list; nothing is saved until Finish.
- Sources: shared picker must let users inspect supported artwork and thumbnails while selecting only folders, remember the browsed location. Preserve native integration where possible.
- Displays: shared monitor outlines remain fully visible, labels inside borders; consistent identification name plus connector including staged names; use Ready. Test wizard and Displays workspace at multiple sizes.
- Playback Mode: equally prominent illustrated Single Monitor and Multi-Monitor choices; independent timing versus coordinated scenes, not a requirement for visually matching artwork. Introduce mode before configuration. Physical single-monitor routes omit irrelevant multi-monitor concepts.
- Discover Scenes: separate focused optional stage; explain filename/folder conventions and optional manual alternatives; Find Scenes, Select All Ready (exclude ambiguous, existing or duplicate proposals), Deselect All and card selection. Keep thumbnails and discovered draft choices.
- Create Scenes: optional separate stage acknowledging discovered scenes, working wallpaper selection using Library-style thumbnails/zoom and configured sources, correct target/replace/cancel behavior and valid-only Add Scene. No persisted changes before Finish.
- Create Sets: dedicated step for both modes; thumbnails and bulk selection, optional linked sources with clear explanation, preserve draft scenes and offer created sets in Rotation. Avoid excessive scrolling through unrelated sections.
- Rotation: shared interval controls, sensible monitor list height, select all, physical order, explicit assignments and unassigned displays. On genuinely fresh installs default to working playback when usable sources/scenes exist (create a suitable source set if necessary); preserve established playback by default. Explicit Configure Later with warning if no wallpaper will display. Retain intentional pause state and guarded application/recovery; no silent assignment of unavailable outputs.
- Review: source/display order, actual mode, assignments, source and interval summary; remove redundant success/explanation text and interactive review preview in favour of mode illustrations. Genuine warnings and recovery remain. Finish applies reviewed draft, starts configured playback, returns to Library without lingering modal dimming.
- Shared UI: tooltips dismiss when scrolling starts, stay within visible viewport, no overlapping tips; whitespace context menu Edit Set when viewing a set, Add Empty Scene while editing multi-monitor; preserve artwork actions. Standardise user-facing mode names.
- Pre-release: eliminate orphaned deleted-set playback sessions safely, verify existing backup contents and restoration, recovery backup, clean-install/upgrade on Site B, real Berzerker first-run and reconfiguration, performance and functional regression, documentation/packaging. Do not merge/release without explicit approval.

Observed on Berzerker: after fresh multi-display setup with four discovered scenes and no rotation choice, both desktops remained black; the library retained eight images. Wizard completion left the main window visibly dimmed, closing/reopening did not help, Plasma restart restored brightness. Investigate the cause rather than assume a modal overlay.

### Source browsing and playback history maintenance

- Sources and Setup share an inline folder browser with cached image previews, a folder-only confirmation, path entry, Up/Home and an optional KDE system folder picker. Remember the last readable location for the lifetime of Plasma; browsing does not persist or modify the catalogue. Cross-restart persistence is not implemented.
- On every successfully read catalogue, remove independent playback histories only for deleted collection IDs. Do not discard histories for existing unbound collections, ordinary folders, unavailable mounts or unreadable catalogues; preserve malformed session documents unchanged. Do not recreate a deleted collection history while switching away from it. Synchronized group session cleanup remains the existing native runtime responsibility.
- Order wizard rotation targets by verified desktop geometry, left-to-right then top-to-bottom; keep unknown positions in stable order at the end. The canonical IDs in saved transaction plans are unchanged.

### Wizard desktop acceptance follow-up (17 December 2026)

The fresh wizard completed and started both displays on Berzerker. The integrated source browser and adaptive route were approved; the post-wizard dimming was not observed. The follow-up removes redundant success/saving copy, uses Title Case for controls and sentence case for explanations, carries accepted draft scenes into the first set without overriding deliberate deselection, uses physical monitor ordering and local paths, and contains rotation controls within a scroll viewport with a fixed navigation footer. Set and manual-scene artwork selection share the inline cached gallery; cancelling multi-selection leaves the prior draft unchanged. The Expert Mode reset uses an offline recovery archive. Linked sources watch the nearest parent directory for recreation and recover eligible scenes; static sets keep explicit membership. If no scene is playable, Now Displaying explains the condition and the desktop clears the invalid current image rather than retaining it indefinitely. Automated checks do not replace direct acceptance on Berzerker and Site B; original backup import and ghost-history checks remain release gates.

### Final desktop acceptance refinements

Discovery retains original filename case and punctuation separately from case-insensitive matching. A uniquely tagged group can be recognised in an ordinary folder; duplicate tags remain ambiguous. Existing manual scene names are not rewritten. The wizard skips manual creation when compatible scenes are available, collapses a saved set's editor, removes linked-folder configuration from initial setup (still available in the normal editor), and defaults fresh rotation to the chosen named set across the selected displays. Advanced options retain explicit arrangement editing and the ability to keep established playback settings. Sources owns manual refresh, and the settings cog contains Setup Wizard and Follow Window’s Display. Reset/import results are dismissible once and successful results expire after 15 seconds; acknowledgement never deletes the recovery archive. Display layout keeps only the necessary vertical padding. The original backup restore and ghost-history export comparison remain desktop release gates.


### Temporary source loss — 18 December 2026

The controlled SMB unmount/reconnect test on Berzerker demonstrated automatic recovery of saved sets, but both desktops became black while the share was disconnected. Supersede the earlier desktop-clearing rule for temporary loss of eligible artwork: suspend logical playback and retain only the last successfully decoded desktop image in memory, for the same playback context. An intentionally empty set or a different unavailable set must not inherit retained artwork. Missing files remain in saved membership but are never eligible for rotation. Returning artwork is decoded again from its original file. Now Displaying distinguishes suspended playback from a deliberate pause or genuinely empty set; Sources and Library explain unavailable folders. No persistent full-resolution fallback is created, so restarting Plasma during an outage may still show the unavailable-source message instead of artwork. Test live SMB loss separately from a controlled unmount.

### Plasma wallpaper configuration gateway

Keep Plasma's wallpaper selector as an entry point, not a second management workspace.
Once Arcane is applied, the gateway opens the existing Library or the Setup Wizard
through the live workspace launcher. It never creates an additional rendering endpoint.
The wizard is routed to a local-folder wallpaper and an already-open wizard retains
its draft. If no suitable wallpaper is active, the gateway explains how to apply
Arcane (or select the local source). All legacy configuration bindings and controls,
including Wallhaven and crossfade, remain available in a collapsed advanced form.

### Scene ownership and legacy catalogue recovery

Scenes created directly inside a set (matrix, companion batch destination,
linked folder or wizard set) are collection-owned. Removing their last set
reference removes the scene record, never the artwork. Shared and standalone
scenes remain available; old catalogues are not bulk-cleaned because they do
not record the scene's original intent. Existing rotations still fall back
to All Compatible Scenes when their named set is removed, but removed scene
IDs are no longer eligible for playback or session history.

When a new matrix review finds a unique unreferenced legacy scene whose
display-to-image mapping exactly matches an unambiguous folder proposal, it
uses the folder's name in the draft and offers explicit adoption on save.
The Save Set confirmation lists only names that will change and explains
future ownership. Saving reuses the existing IDs to avoid duplicates;
cancelling changes nothing. Save and Play and Add to Set retain their original
intent. Concurrent-reference and membership checks run under the catalogue lock. No automatic renaming of
referenced scenes, and no guessing between competing saved mappings.
Natural numeric ordering is used for the initial matrix review; existing
custom orders and deliberately named shared scenes are preserved.

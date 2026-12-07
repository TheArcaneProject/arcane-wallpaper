# Arcane Wallpaper terminology

These definitions are the vocabulary for UI labels, documentation and catalogue design.

| Term | Definition |
| --- | --- |
| Wallpaper | One image (potentially animated media in a later release). |
| Library | Complete catalogue of available wallpapers, sets and collections. |
| Source | A location or provider from which wallpapers are obtained. |
| Display | Registered monitor with persistent identity and configuration. |
| Set | One coordinated arrangement: one wallpaper per participating display, at least two displays. |
| Collection | Named pool of individual wallpapers, sets, or both. A collection is not itself a playback engine. |
| Rotation group | Two or more displays with a shared rotation timer and coordinated set playback. |
| Rotation | Cycling through eligible wallpapers or sets. |
| Assignment | Explicit association between an individual wallpaper and one or more displays. |
| Companion | Suggested candidate for inclusion alongside another wallpaper in a set. |
| Active collection | Collection supplying a display or rotation group. |
| Active wallpaper | Image currently displayed, not a library selection. |
| Selected wallpaper | Image selected for an operation in the library. |
| Queue / history | Remaining playback items / previously played items. |
| Favourite / exclusion | Preferred item / deliberately omitted item. |
| Profile | Future saved desktop-wide configuration. |

Sets define what appears together. Collections define what can play. Rotation groups define which displays play together. Playback settings define how and when items change.

## Playback contract (target design)
Independent: one display rotates through individual wallpapers in its active collection. Synchronised: a group rotates through complete compatible sets in its active collection. Mixed collections may contain both item kinds; only the relevant kind is eligible for the target playback mode. A static wallpaper or set does not advance automatically. Multiple independent displays and disjoint groups can coexist. Collections reference images and set IDs without copying, moving or renaming original artwork. An image or set may belong to multiple collections.

## Implementation boundaries
Live set playback has passed the user's native and desktop checks. Existing groups still use all compatible saved sets until collection binding is introduced. This first collection stage stores manual local image references and saved set IDs, supports empty collections for editing, and removes a deleted set's references atomically. Folder-backed/rule-based collections, active collection bindings, independent collection playback, group collection filtering and profile support follow separately. No existing playback configuration changes merely by creating a collection.

Independent collection selection is now implemented on the development branch. A collection explicitly chosen for a display takes precedence over solo folder/tag/assignment eligibility, with solo exclusions still applied. Existing folder settings remain intact; clearing the binding restores them. Group and legacy duo modes take precedence. The same collection may be used independently by multiple displays. The selected collection ID is persistent, but switching playback sources resets the existing per-display queue/history. Group collection binding remains a subsequent stage.

Synchronised collection selection is implemented on the development branch. Existing groups with no collection binding use all compatible sets. A selected collection contributes only its complete readable sets with exact display membership, never individual wallpapers. Changing the collection on an enabled group updates its pool without disabling synchronisation. An empty or incompatible collection stops rotation rather than broadening eligibility; existing wallpaper remains visible. Remove a group’s collection binding before deleting that collection.

User-facing terminology: rotation groups are an internal persistent synchronisation mechanism. The ordinary workflow is independent or synchronised playback; users choose participating displays and a compatible collection, not a mandatory named group. Advanced playback retains editing of saved arrangements for migration and troubleshooting.

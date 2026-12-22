# Monitor tagging

Open Displays, select a registered display and choose **Monitor Tags…** from its actions menu. Use `21x9` on the ultrawide display and `16x9` on the other, or leave tags blank for automatic aspect-ratio matching in scene discovery. No fallback folder is required and the rotation interval and saved sets are not changed. Legacy Duo playback must be disabled before changing its linked tags.

Matching is case-insensitive, literal, and restricted to filename tokens (not folder names or extensions). Blank tags preserve unrestricted rotation. Tagged desktops exclude untagged files and files that only match another tag. Wallhaven is unchanged. The library, manual selection, slideshow and navigation use the same filtered catalogue. If no files match, the wallpaper is blank rather than falling back to an incorrect tag.

Tags are saved in Plasma's per-desktop wallpaper configuration. This is not a persistent physical-monitor identity registry, and changes to monitor layout or activities may require reconfiguration. Tags can also identify artwork during multi-monitor scene discovery. Changes do not rewrite existing saved scene mappings or folder-link rules.

## Tests

```sh
node tests/monitor-tags.test.js
```

Desktop acceptance: select the same folder with two differently tagged images on both monitors, set respective tags, confirm the library and Next/Previous cannot select the wrong tag, restart Plasma, confirm tags persist, clear a tag to restore ordinary rotation, and verify a nonexistent tag displays no image.

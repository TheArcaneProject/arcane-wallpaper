# Companion discovery and aspect ratio browsing

Browse by Aspect ratio uses actual local image headers, not filenames. Approximate standard categories use a 3.5% logarithmic tolerance; exact reduced ratio is shown in the tooltip. Unknown metadata remains separate. Indexing is asynchronous and refreshed when image paths change or Refresh is pressed. Recommendations are based on aspect ratio of available local displays, not resolution or enforced assignments. Existing grouping preference is retained; new configurations default to aspect ratio.

Select a wallpaper: green outlines identify confirmed saved-set members or detected tagged companions, amber outlines identify same-folder suggestions. Saved sets take precedence. Matching stems with unique tags or distinct tags forming one unambiguous group in any folder are stronger evidence. Matching is case-insensitive; suggested scene names retain filename capitalisation and punctuation, with the tag and adjacent separators removed. Existing saved names are never rewritten. Ordinary folders of at most eight images yield weaker suggestions. Show related clears search and category restrictions to expose hidden companions. Create set opens an editable draft with a suggested name, and prefilled assignments where unique explicit assignments, tags or close aspect matches permit. Conflicts remain blank. Saving is explicit. Activation remains a one-off request on available independent local displays; continuous set rotation is a later stage.

Manual selection: normal click selects one image; Ctrl-click toggles individual images, including across folder and aspect-ratio categories. Right-click a selected image to preserve the selection and choose Create set from N selected images. All chosen images must be assigned before saving; no extra images are inserted automatically. Single-image companion discovery remains available. Clear selection resets the selection. Multi-image assignment also uses the explicit selection. Wallpaper Library is the first action in the Arcane desktop submenu and flat fallback.

## Recommended filenames

Use **chapter number – artwork title – monitor tag**, with the tag at the end:

```text
01 - The Eve of the War - 16x9.png
01 - The Eve of the War - 21x9.png
02-03 - Horsell Common and The Heat Ray - 16x9.png
02-03 - Horsell Common and The Heat Ray - 21x9.png
```

Keep companions in the same folder with exactly matching titles and unique monitor tags. Zero-padding chapter numbers makes filenames sort naturally in file managers and Arcane. Prefix tags such as `21x9-Mountain-Sunset.jpg`, custom monitor tags and the existing dedicated-folder conventions remain supported. The convention is optional; manual scene assignment does not require renaming. A dedicated folder containing one artwork per distinct monitor tag can also form a scene when titles differ (including consecutively numbered titles). When a numeric aspect tag has no matching configured monitor tag, Arcane tries its nominal ratio against the available local displays using the same conservative close-fit rule as image metadata. Explicit assignments and configured tag matches retain priority; ambiguous matches require review.

Library tiles use a compact artwork title and separate numeric filename-tag indicator for unambiguous recognised aspect-format tags; the full filename remains in the artwork details, preview and selection footer. The indicator identifies the filename tag, not a measured image ratio. The Aspect ratio browser still uses image metadata. Untagged or ambiguous names and custom non-numeric tags retain the full filename. Filename sorting continues to use the real filename.

Arcane does not rename artwork or migrate saved URL references automatically. Renaming an existing file outside Arcane can make its saved scene, set or assignment unavailable. Use the new convention for new artwork, or deliberately reassign renamed files in existing sets.

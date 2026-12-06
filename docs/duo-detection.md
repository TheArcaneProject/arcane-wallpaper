# Duo wallpaper detection

This stage detects pairs and shows companion filenames, relative directories, a set count and a Paired wallpapers library filter. It does not change rotation or synchronise monitors yet.

Use Local folder, Include subfolders and the same source directory on both monitors. Set each Monitor tag. The other tag is automatically inferred for 21x9 / 16x9; custom tags can be set using Companion tag.

Rules:
- Same directory, matching filename stems after removing the respective tags (case-insensitive; surrounding separators ignored).
- Under any directory named Duo, exactly one eligible filename per tag can form a pair even if the stems differ. A larger ambiguous directory does not receive a folder-based fallback.
- Duplicate matching stems are ambiguous and are not paired; files containing both tags or repeated tags are ignored.
- A detected pair is catalogue metadata only. Exclusions and playback are still per desktop, not pair-level.
- Different directories never form a pair. No files are modified.

Run:
```sh
node tests/monitor-tags.test.js
node tests/wallpaper-pairs.test.js
```
Desktop acceptance: use the existing Test directory with Test and Test2 pairs and the nested Test pair; expect 3 pairs and distinguish the nested copy by relative path. Select the full wallpaper root and confirm the existing Duo subfolders are detected. Compare both libraries and verify playback remains independent. No C++ rebuild is needed.

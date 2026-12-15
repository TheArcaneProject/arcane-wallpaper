# Library and Sets workflow recovery

Branch fix/v1.7.1-library-workflow starts from the tested recovery revision
54cbd7e. Keep the recovery branch, usability branch and main unchanged.

Phase 1: recursive folder selection; separate expand/collapse; recursive counts;
display-only filtering from central catalogue using explicit assignments and
existing filename tag fallback; prune selections excluded by the display filter
without breaking intentional cross-folder selection; desktop rubber-band selection.

Phase 2: reuse Library for set selection, preserve draft and cancellation.
Phase 3: proportional scene matrix, useful zoom and compact row controls.
Phase 4: functional, performance and desktop acceptance. Retain the small-set
rollover observation; no further playback modifications in this batch.

Design choices: display filter does not mutate assignments or rotation; hidden
selections across ordinary folder/search filters remain intentional. Rubber band
selects intersecting visible tiles, including Ctrl additive and reverse drags;
edge autoscroll is not implemented in this initial pass.

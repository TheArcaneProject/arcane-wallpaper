# Persistent preview cache (experimental)

Independent branch perf/persistent-preview-cache from verified workflow revision
5643513. Do not merge or install until CI and real desktop acceptance. Unresolved
selection/pairing issue is separate from the preview architecture.

Native image provider uses a shared disk directory under XDG_CACHE_HOME:
arcane-wallpaper/previews-v1. Each local source is fingerprinted by canonical
path, byte length and modification time; versioned directory isolates formats.
Four longest-edge tiers: 256, 512, 1024, 2048. Never upscale small originals.
Auto orientation; convert known colour profiles to sRGB; JPEG quality 92 or PNG
for alpha. Generate all tiers in a single decode when practical. Atomic writes
and per-source lock prevent partial files/concurrent writers. Budget defaults
to 2048 MiB, range 128–16384 MiB; oldest modified/accessed preview entries are
evicted. Read/write failure falls back to a bounded original decode. No source
file modifications. Remote sources bypass the provider.

Two foreground workers and a separate single-thread prewarm pool prevent
queued background generation from occupying both visible-preview workers.
Foreground misses generate only the requested tier, and a busy source lock
falls back to a bounded decode instead of waiting for all tiers. Background
prewarm fills missing tiers in one pass. Qt retains loaded textures while new
tiers load.
Cache is persistent across tabs, engines and restarts; Qt's existing texture
cache remains the in-memory layer. Original wallpaper rendering unchanged.

Limitations: fingerprint is metadata-based (same size and mtime changes need
explicit invalidation); budgets and accesses are best-effort under concurrent
processes. Disk preparation progress and memory usage require further
instrumentation; provider does not guarantee seamless zoom if delegates are
destroyed. Validate native tests, QML integration, cold/warm timings and real
large-collection zoom before release.

Integration: common ArcanePreview in Library, Sets, scene review, playback,
queue, sequence view, desktop layout previews, and legacy companion/scene tools.
Full-size image viewer and desktop source unchanged. Stable 512 tier for Library
zoom, 1024 for Sets, 2048 for large preview. Split zoom preference writes from
refresh. Prewarm after source scan or Library discovery. Budget control in
Advanced settings. Compare against workflow branch; cold first request includes
generation cost. Warm restart and large Library layout tests still needed.

Cold benchmark at 06ac097 (three repetitions, synthetic desktop JPEGs):
first gallery tile median 122 ms versus 879 ms before caching; last-tile scroll
1404 ms versus 0 ms; first forward playback step 1122 ms versus 2 ms.
The foreground-only miss path and separate prewarm pool address these stalls;
repeat the comparison and test real artwork before accepting the change.

At 4d5f8c5 both CI workflows passed. Median cold gallery first tile 77 ms,
last-tile readiness 548 ms and first forward playback step 104 ms (down from
122, 1404 and 1122 ms respectively at 06ac097). Sets-to-playback was 77 ms
versus 20 ms; cold scroll and first forward step remain slower than the
pre-cache baseline. Peak gallery RSS after tab switch was about 184 MiB.
The benchmark now runs cold and warm phases in separate processes with the
same fixture paths and persistent cache, but fresh configuration and catalogue
for each phase. Each revision, repetition and suite gets its own cache root.
This measures actual reuse across process restart without touching live data.
Synthetic readiness measurements do not establish desktop frame pacing or
real artwork performance; no acceptance is implied.

Warm restart benchmark d65c818 passed: median gallery first tile 43 ms,
last tile 42 ms, initial playback 26 ms. Desktop feedback nevertheless showed
Library zoom remained unsatisfactory. Library now separates sorting/grouping
from column packing and virtualises by artwork URL rather than row identity.
Retained tiles receive geometry changes without reloading textures; zoom
input and visible model reconciliation are coalesced per frame. Regression
coverage exercises identity, bounds, scroll and grouped geometry; the new
Library viewport benchmark uses real preview components and a zoom sweep.
Full-window desktop frame pacing and interaction acceptance remain required.

Library zoom accepted by the maintainer on the desktop at be3cca2.
Now Displaying retains visited preview delegates with a 512 MiB aggregate
estimated decoded-pixel/texture allowance split among monitor columns and a
48-entry per-column ceiling. Current, adjacent and last presented artwork
are protected, even if they temporarily exceed the estimate. Eviction is
least-recently-visited first. This is an estimate, not a hard process RSS or
VRAM cap; Qt/driver caches can retain additional allocations. On a miss, the
previous complete scene remains displayed until all requested monitor previews
are ready (or have failed). Target switches do not display another target's
artwork. The existing source, resolution and desktop playback logic are
unchanged. New regression tests cover a revisit after more than three scenes,
object identity, budget eviction and holding the prior pair during a miss.
Performance comparison adds two complete sequential cycles in one process.

403a417 passed regression and playback benchmark: 12 paired scenes retained,
second cycle median 1 ms and maximum 2 ms in synthetic readiness testing.
Desktop feedback still reported a slight delay in a three-image set. The
follow-up defers automatic Library UI refreshes while Now Displaying is
active; engine snapshots, explicit refreshes and validation still run.
Deferred UI state is refreshed on leaving playback. Reuse one central image
list per refresh. Advanced playback includes an opt-in timing checkbox.
ARCANE_TRANSITION journal records cover command return, first snapshot and
queue refresh, preview readiness, first subsequent window frame swap, native
catalogue validation/dispatch and session persistence, desktop source
assignment and image readiness. Frame swap is a proxy, not physical scanout;
separate desktop endpoint records can be correlated by timestamps. No paths
are included in the new timing records. Diagnostics are off by default and
not persisted. Native rebuild required. Real desktop measurement pending.

Desktop acceptance at 3bb4198: Library zoom fluid and no visible loading
indicator on repeated independent transitions in a three-image set. The
journal showed most end-to-end latency was inside independent command
processing, rather than catalogue validation. The follow-up batches nested
independent local Next/Previous operations (including automatic advance) into
one synchronous configuration write and one final playback publication. All
configuration values and session snapshots are still staged at their existing
logical points; there is no delayed write timer or change to queue semantics.
A library refresh supersedes a separate playback publication and shares one
eligible list. Group and legacy playback are not batched. Diagnostics report
write requests versus actual writes, configuration flush time, and staged
rather than persisted state inside the transaction. Tests cover nesting,
return values, per-instance isolation, empty operations and exception cleanup.
The isolated tests do not run Plasma's WallpaperItem or KConfig backend;
repeat desktop journal measurements and session restart validation before
accepting the new persistence path.

Now Displaying keyboard navigation: Left/Right invoke the same Previous/Next
commands as the transport buttons for the inspected display or synchronised
arrangement. Shortcuts are scoped to the visible page and respect transport
availability, focused value editors and open popups. Auto-repeat is disabled
to avoid accidental rapid-fire changes when holding a key. Transport tooltips
advertise these shortcuts only in the workspace where they are enabled.

Dense Library scrolling follow-up: retain URL-keyed delegates when geometry
changes, reuse departing model slots for incoming URLs, and trim surplus slots
to the buffered viewport. Reconciliation skips unchanged viewport spans;
visible artwork takes precedence over the direction-biased buffer. Library
preview requests settle to a 256/512/1024 tier using physical pixel width and
hysteresis after a 350 ms zoom debounce. Recycled images must not display
previous artwork under a new filename, so Library tiles disable retain-while-
loading; full artwork and playback remain unchanged. Tooltip objects and their
metadata calculations are deferred until the 650 ms hover threshold. Hidden
captions skip unnecessary computation; selected, displaying and eligible URL
lookups are shared. Tests exercise slot reuse, correct geometry and identity,
preview tier hysteresis and directional ordering. The benchmark adds 360
unique synthetic image paths and two full scroll passes in both cold and warm
processes; readiness timings include polling delay and are not GPU frame times.
Real desktop scroll pacing and interaction checks remain necessary.

Scroll reversal refinement: keep a bounded set of recently departed URL-keyed
slots (nearest the current viewport) hidden, rather than immediately replacing
their ready image objects. The extra retention estimate is at most 48 MiB of
decoded pixels plus textures (96 slots at 256px, 24 at 512px, six at 1024px).
The visible and directional buffer still have their existing allocation. A
geometry change discards surplus old slots. The estimate is not a hard RSS
limit. First-time and sufficiently distant artwork can still load; the fix
is intended to reduce, not guarantee elimination of, scrolling flashes.
The right-button-only Gallery context overlay resolves the clicked artwork
from current geometry. Empty space clears selection, an artwork opens its
existing menu, and cancellation suppresses further rubber-band updates until
release. Escape also cancels an active band and clears the selection.

Library resolution handoff: a dedicated LibraryTilePreview owns two image
layers. The old tier stays visible only while its artwork identity still
matches the tile; the new tier is promoted after Image.Ready and a current
source/identity check. The old layer is then released. Recycled URLs hide old
artwork immediately, and stale responses cannot promote. Parked tiles retain
their current tier without requesting upgrades until reactivated. The second
image is transient; both tiers can coexist during an upgrade, so peak memory
can temporarily exceed the steady-state retention estimate. Other preview
consumers and desktop rendering are unchanged. Tests cover continuity, rapid
changes, recycled identity, errors, parked tiles and dense tier handoff. CI
readiness samples are not a guarantee of physical GPU presentation timing.


## Desktop acceptance before merging

The Library zoom/scroll responsiveness and independent playback speed have
been accepted provisionally on the real desktop at d3d5eb6. The new tests
exercise distinct per-monitor artwork across four scenes, three members,
forward/reverse navigation and native runtime reconstruction from disk.
The independent-session test combines the actual JS serializer, batching
helper and queue ordering with a simulated configuration flush. Neither
substitutes for a running Plasma instance and its KConfig backend.

Use an existing known-good multi-monitor set (do not overwrite or recreate
the user's collection merely to test). Pause the rotation to eliminate
automatic timer changes. Record the scene name and artwork on each monitor,
the first Up next entry, History and interval. Advance twice, reverse once
and verify each monitor displays the corresponding member of the same scene.
Close and reopen the workspace, then restart plasmashell while still paused.
Verify the same scene, member mapping, history, upcoming queue, pause and
interval survive, and that Next follows the recorded queue. Repeat on an
independent set with at least three wallpapers, advancing twice then reversing
once before the restart. Check that the other independent display is
unaffected. Restore the original pause state when finished.

The earlier multi-monitor set creation/pairing issue is a separate workflow
from this playback acceptance and remains open until reproduced and checked.
No merge or release is implied by passing the isolated tests.

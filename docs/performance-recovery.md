# v1.7.1 performance recovery

## Release gate

Keep main, the released tag and fix/v1.7.1-usability unchanged. Do not merge
a candidate until functional tests and the owner's desktop performance checks
pass. No feature removals or quality reductions without agreement.

## Control revisions

- v1.7.0 (b88300adea833fafbd97e29970ac9aa14d0fd985): release baseline.
- fe22e4d94d69ac3e9d7bb64fa4a0acac56cce2ac: gallery changes, original preview loader.
- ec326b2e6bb4ee321d46d1185869fd1945cb6451: current preview and queue changes.

## Reproducible isolated test

Run `bash scripts/benchmark-playback.sh` from this branch. Requires the same
Qt/CMake build dependencies as scripts/test-all.sh. No installation, sudo,
live configuration or modification of the working tree. Each revision is
exported into a temporary directory, built with its own native module and
tested in a separate process. Each run has an isolated XDG configuration,
data and cache directory. The synthetic JPEG pairs have 3440x1440 and
2560x1440 source sizes. Default three repetitions; rotated execution order.
The test checks actual requested image source, Image.Ready, visibility and
nonzero painted dimensions before recording readiness.

Optional ARCANE_PERF_SCENES points to a read-only JSON array of at least eight
distinct pairs, e.g. [{"normal":"/absolute/bella.jpg","wide":"/absolute/blossom.jpg"}, ...].
Use the same manifest for all revisions. ARCANE_PERF_REPETITIONS controls
repetitions, ARCANE_TEST_JOBS controls build parallelism. Explicit ref
arguments override the default comparison revisions.

Logs contain ARCANE_PERF_REVISION, ARCANE_PERF_RUN and ARCANE_PERF records.
Compare median and tail bothMs separately for first, forward, reverse and
tab-return, and individual display readiness. updateMs is synchronous
snapshot/refresh cost. Peak RSS includes Qt and fixture generation and is
only a coarse process-level memory measure. The test uses a fake playback
engine and the actual PlaybackPage QML; software rendering, not real desktop
presentation or full gallery contention. "First" means a fresh page/process,
not a cold filesystem cache. Polling adds timing uncertainty. No millisecond
pass threshold in CI; a timeout or wrong image fails the test.

## Follow-up isolation (after baseline results)

1. Compare adaptive vs fixed gallery decode bounds at equal zoom and count.
2. Measure background gallery refresh/decode work while Now Displaying is open.
3. Compare original vs stable previews, preloading and paired readiness
   independently; keep queue controls and layout intact.
4. Compare queue reconcile vs replacement with equal queue lengths.
5. Measure layout churn, RAM and actual desktop playback. Record results before
   promoting any patch. Current timing harness measures only the playback
   page, not full-workspace scrolling or cross-gallery contention.
6. Desktop acceptance with identical real files, display targets, window,
   zoom and set order; test cold first opening, successive Next/Previous,
   tab returns, scrolling, memory and unchanged desktop playback. Take
   repeated measurements, not a single anecdotal run.

## Baseline results — CI run 49480537331

Median bothMs (milliseconds), three repetitions. First n=3, forward n=18,
reverse n=15, tab-return n=15 per revision.

| Revision | First | Forward | Reverse | Tab-return |
|---|---:|---:|---:|---:|
| v1.7.0 | 296 | 91.5 | 95 | 1 |
| pre-cache | 358 | 91 | 94 | 1 |
| current | 508 | 2 | 2 | 117 |

Max bothMs respectively: baseline 296/113/120/2; pre-cache 359/107/120/2;
current 511/3/3/124. Preloading is effective in isolation, but cold entry
and returning to the tab regress. No peak RSS record was captured in these
CI logs; do not infer memory use from timing. The original desktop regression
is not yet reproduced in this playback-only test.

## Candidate A — retain bounded cache while hidden

Change only hidden-page cache reconciliation: skip syncCache while hidden,
keep existing images, resume reconciliation on visibility. No new hidden
image requests through syncCache. Existing monitor lifetime and maximum three
images per monitor are unchanged. Add functional tab-return identity assertions.
The runner now includes HEAD as a fourth revision to measure the candidate
against all three controls on the same CI worker. Keep candidate isolated
until results and desktop acceptance. First-load prioritisation and full
workspace contention remain separate experiments.

## Candidate A results — CI run 49481707381

All functional tests passed. Median bothMs, same worker:

| Revision | First | Forward | Reverse | Tab-return |
|---|---:|---:|---:|---:|
| v1.7.0 | 308 | 94 | 99 | 1 |
| pre-cache | 384 | 94 | 102 | 1 |
| current | 534 | 2 | 2 | 120 |
| A | 532 | 3 | 2 | 1 |

A's maximum values: 542/4/3/2 ms. Retain A for further isolated testing.

## Candidate B — prioritise current previews

On top of A, defer adding missing neighbour preview items until all current
monitor items are ready or have reported an error. Keep existing cached
neighbours and the three-item bound. Reconcile on the readiness transition.
Do not change queue loading, preview sizes, layouts or the paired display
policy in this experiment. Compare B with A and the original three controls.
If cold entry improves but navigation worsens, inspect that tradeoff before
promoting. Full-gallery and real-desktop tests remain necessary.

## Candidate B results — CI run 49484092459

All functional tests and performance comparison passed. Median bothMs:

| Revision | First | Forward | Reverse | Tab-return |
|---|---:|---:|---:|---:|
| v1.7.0 | 349 | 108 | 112 | 1 |
| pre-cache | 424 | 105.5 | 113 | 1 |
| current | 598 | 3 | 3 | 135 |
| A | 595 | 2 | 2 | 1 |
| B | 566 | 2.5 | 2 | 1 |

B improves initial entry modestly, but remains slower than baseline. No desktop
conclusion yet. Inspection also confirms that the hidden Library refresh path
already existed in v1.7.0; increased image work due to gallery changes remains
an untested hypothesis, not a demonstrated cause.

## Candidate C — initial queue decode priority

On B, defer the first queue thumbnail source assignment until the current pair
has settled (or a selected target has no current images). Keep queue text and
controls available, and never clear the queue sources on later scene or tab
changes. Assert queue thumbnails actually load in functional tests. Compare
with B on the same worker. Also emit process high-water RSS from inside the
QtTest function so the previous missing post-test memory record can be recovered.
This includes synthetic fixture generation, not just preview cache memory.

## Candidate C results — CI run 49484823975

All functional tests and benchmark passed. Median bothMs and end process
peak RSS (KiB), three repetitions:

| Revision | First | Forward | Reverse | Tab-return | RSS KiB |
|---|---:|---:|---:|---:|---:|
| v1.7.0 | 296 | 91 | 98 | 1 | 108944 |
| pre-cache | 358 | 91 | 94 | 1 | 108860 |
| current | 509 | 2 | 2 | 115 | 125196 |
| A | 508 | 2 | 2 | 1 | 124728 |
| B | 482 | 3 | 2 | 1 | 124604 |
| C | 56 | 2 | 2 | 1 | 126516 |

C maxima 58/4/3/2 ms; peak RSS 126800 KiB. Initial queue source assignment
was a substantial contributor to initial preview latency in this harness.
Keep C as the current candidate. The process peak is about 17 MiB above
v1.7.0, includes fixture generation and software rendering, and does not
measure Plasma's overall memory or GPU utilisation.

## Expanded gallery comparison

No production changes in this step. Run an additional test in a fresh process
using the real CollectionsPage GridView and a temporary catalogue containing
one pair per source scene. Measure first tile, scroll to last tile, return,
zoom and immediate Sets-to-Now-Displaying switch after a gallery size/scroll
change. Check actual loaded images and report cell sizes and cacheBuffer.
The old release receives only an objectName in its temporary exported QML
for test lookup. Default comparison now uses v1.7.0, pre-cache, original
current and HEAD; A/B timing controls remain recorded above.

These timings are not scrolling frame rates, equal-pixel comparisons or a
full LibraryWindow benchmark; cell sizing differs by revision. The gallery
and playback share a QML engine in the test, but use a fake playback backend.
Desktop validation and any necessary further isolation remain required.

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

No production code changes in this initial instrumentation commit.

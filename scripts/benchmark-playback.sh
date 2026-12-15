#!/usr/bin/env bash
# No installation, live config access, checkout of the current worktree or sudo.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-offscreen}"
export QT_QUICK_BACKEND="${QT_QUICK_BACKEND:-software}"
export QT_QUICK_CONTROLS_STYLE=Basic
export XDG_RUNTIME_DIR="$tmp/runtime"
mkdir -m 700 "$XDG_RUNTIME_DIR"
jobs="${ARCANE_TEST_JOBS:-2}"
qml_dir="${ARCANE_QML_INSTALL_DIR:-/usr/lib/qt6/qml}"
repetitions="${ARCANE_PERF_REPETITIONS:-3}"
[[ "$repetitions" =~ ^[1-9][0-9]*$ ]] || { echo 'Invalid repetition count' >&2; exit 2; }
if [[ -n "${ARCANE_PERF_SCENES:-}" ]]; then
    export ARCANE_PERF_SCENES="$(realpath -- "$ARCANE_PERF_SCENES")"
fi
refs=("$@")
if (( ${#refs[@]} == 0 )); then
    refs=(v1.7.0 fe22e4d94d69ac3e9d7bb64fa4a0acac56cce2ac ec326b2e6bb4ee321d46d1185869fd1945cb6451 HEAD)
fi
for i in "${!refs[@]}"; do
    ref="${refs[i]}"
    sha="$(git -c safe.directory="$root" rev-parse --verify "$ref^{commit}")"
    src="$tmp/source-$i"
    mkdir "$src"
    git -c safe.directory="$root" archive "$sha" | tar -x -C "$src"
    cp tests/performance/qml_test_main.cpp "$src/native/qml_test_main.cpp"
    cp tests/performance/tst_playback_performance.qml tests/performance/tst_gallery_performance.qml "$src/tests/qml/"
    if [[ -f "$src/contents/ui/LibraryGalleryViewport.qml" && -f tests/performance/tst_library_performance.qml ]]; then
        cp tests/performance/tst_library_performance.qml "$src/tests/qml/"
    fi
    # The released gallery predates this test objectName. Only name the existing
    # GridView in the temporary exported copy; no production logic is altered.
    if ! grep -q 'objectName:"setsPreviewGallery"' "$src/contents/ui/CollectionsPage.qml"; then
        sed -i 's/id:gallery;Layout.fillWidth:true/id:gallery;objectName:"setsPreviewGallery";Layout.fillWidth:true/' "$src/contents/ui/CollectionsPage.qml"
        grep -q 'objectName:"setsPreviewGallery"' "$src/contents/ui/CollectionsPage.qml"
    fi
    cmake -S "$src/native" -B "$src/build" -DBUILD_TESTING=ON -DARCANE_QML_TESTS=ON -DARCANE_QML_INSTALL_DIR="$qml_dir"
    cmake --build "$src/build" --target arcane_qml_test --parallel "$jobs"
    printf 'ARCANE_PERF_REVISION %s %s\n' "$i" "$sha"
done
# Rotate the run order to reduce systematic warm-machine bias.
for ((r=0;r<repetitions;r++)); do
    for ((n=0;n<${#refs[@]};n++)); do
        i=$(((n+r)%${#refs[@]}))
        src="$tmp/source-$i"
        suites=(playback gallery)
        [[ ! -f "$src/tests/qml/tst_library_performance.qml" ]] || suites+=(library)
        for suite in "${suites[@]}"; do
            # Unique cache for every revision/repetition/suite; warm run gets
            # the exact same source paths and disk cache in a fresh process.
            cache_root="$tmp/fixtures-$i-$r-$suite"
            for phase in cold warm; do
                case "$suite" in playback) marker=ARCANE_PERF_RUN;; gallery) marker=ARCANE_GALLERY_RUN;; library) marker=ARCANE_LIBRARY_RUN;; esac
                printf '%s revision=%s repetition=%s phase=%s\n' "$marker" "$i" "$((r+1))" "$phase"
                dense=0; [[ "$suite" != library ]] || dense=1
                ARCANE_PERF_DENSE="$dense" ARCANE_PERF_ROOT="$cache_root" QML_IMPORT_PATH="$src/build/test-imports" QML2_IMPORT_PATH="$src/build/test-imports" \
                  "$src/build/arcane_qml_test" -input "$src/tests/qml/tst_${suite}_performance.qml" -import "$src/build/test-imports"
            done
        done
    done
done

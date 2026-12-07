#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
build_dir="${ARCANE_TEST_BUILD_DIR:-build/tests}"
qml_dir="${ARCANE_QML_INSTALL_DIR:-/usr/lib/qt6/qml}"
jobs="${ARCANE_TEST_JOBS:-2}"

printf '\n== Arcane Wallpaper: configure and build ==\n'
cmake -S native -B "$build_dir" -DBUILD_TESTING=ON -DARCANE_QML_TESTS=ON -DARCANE_QML_INSTALL_DIR="$qml_dir"
cmake --build "$build_dir" --parallel "$jobs"
printf '\n== Native and QML tests ==\n'
ctest --test-dir "$build_dir" --output-on-failure --no-tests=error
printf '\n== JavaScript regression tests ==\n'
node --test tests/*.test.js
printf '\nAll configured Arcane Wallpaper tests passed. No installation performed.\n'

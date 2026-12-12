#!/usr/bin/env bash
set -euo pipefail
source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
build_root=${DOTS_BUILD_DIR:-"$source_dir/build"}
jobs=${DOTS_BUILD_JOBS:-2}
for app in quasar control-center session-dialog; do
  cmake -S "$source_dir/apps/$app" -B "$build_root/$app" -DCMAKE_BUILD_TYPE=Release -DGF_DEV_INSTALL=OFF
  cmake --build "$build_root/$app" --parallel "$jobs"
done
printf '\nBuild finished under %s. No executables were installed or replaced.\n' "$build_root"
printf 'See README.md for installation instructions.\n'

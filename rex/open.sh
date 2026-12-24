#!/bin/bash
# Lays an app out in Rex like a small editor of its own: files on the left, the code beside them, and below it the build, the tests and what
# the app prints. Run by `swift-multiplatform rex`, in the app's folder.
#   open.sh <the swift-multiplatform command> <android|linux> <the app's folder>
set -euo pipefail
TOOL=$1 PLATFORM=$2 APP=$3 NAME=$(basename "$3") HERE=$(cd "$(dirname "$0")" && pwd)
command -v rex >/dev/null || { echo "Rex is not installed." >&2; exit 1; }
for program in micro yazi; do command -v $program >/dev/null || { echo "The editor and the file list are missing: brew install micro yazi" >&2; exit 1; }; done
# Asks here which phone, if there are several, not in the panes.
[ "$PLATFORM" != android ] || "$TOOL" android pick
block() { grep -oE 'block:[0-9a-f-]{36}' | head -1; }
pane() { rex split -b "$1" --split="$2" --ratio "$3" --label "$4" --focus=false --cwd "$APP" --json "${@:5}" | block; }

first=$(find "$APP/source/app" "$APP/source" -name '*.swift' 2>/dev/null | head -1)
editor=$(rex window new "$NAME" --cwd "$APP" --json -- micro ${first:+"$first"} | block); [ -n "$editor" ] || { echo "Rex opened no tab." >&2; exit 1; }
start=$APP; [ ! -d "$APP/source" ] || start=$APP/source
pane "$editor" left 20 files --env "EDITOR_BLOCK=$editor" --env "YAZI_CONFIG_HOME=$HERE/files" --env "REX_OPEN=$HERE/edit.sh" -- yazi "$start" >/dev/null
build=$(pane "$editor" below 35 build -- "$HERE/again.sh" now "Build and run" "$TOOL" "$PLATFORM" run)
if [ "$PLATFORM" = linux ]; then tests=$(pane "$build" right 50 tests -- "$HERE/again.sh" wait "Tests" "$TOOL" linux test)
else
  tests=$(pane "$build" right 66 tests -- "$HERE/again.sh" wait "Tests" "$TOOL" test)
  pane "$tests" right 50 log -- "$TOOL" android logs --follow >/dev/null
fi

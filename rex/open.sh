#!/bin/bash
# Lays an app out in Rex like a small editor of its own: files on the left, the code and the tests beside them, and below what
# the app prints and the build. Run by `swift-multiplatform rex`, in the app's folder.
#   open.sh <the swift-multiplatform command> <the app's folder>
set -euo pipefail
TOOL=$1 APP=$2 NAME=$(basename "$2") HERE=$(cd "$(dirname "$0")" && pwd)
command -v rex >/dev/null || { echo "Rex is not installed." >&2; exit 1; }
for program in micro yazi; do command -v $program >/dev/null || { echo "The editor and the file list are missing: brew install micro yazi" >&2; exit 1; }; done
# The new pane's: a split names the pane it was split from first.
block() { grep -oE 'block:[0-9a-f-]{36}' | tail -1; }
pane() { rex split -b "$1" --split="$2" --ratio "$3" --label "$4" --focus=false --cwd "$APP" --json "${@:5}" | block; }

first=$(find "$APP/source/app" "$APP/source" -name '*.swift' 2>/dev/null | head -1)
editor=$(rex window new "$NAME" --cwd "$APP" --json -- micro ${first:+"$first"} | block); [ -n "$editor" ] || { echo "Rex opened no tab." >&2; exit 1; }
start=$APP; [ ! -d "$APP/source" ] || start=$APP/source
pane "$editor" left 20 files --env "EDITOR_BLOCK=$editor" --env "YAZI_CONFIG_HOME=$HERE/files" --env "REX_OPEN=$HERE/edit.sh" -- yazi "$start" >/dev/null
build=$(pane "$editor" below 25 build --env "PICK=$TOOL" -- "$HERE/again.sh" now "Build and run" "$TOOL" run)
pane "$editor" right 36 tests -- "$HERE/again.sh" wait "Tests" "$TOOL" test >/dev/null
pane "$build" left 60 log -- "$TOOL" logs >/dev/null

#!/bin/bash
# Lays an app out in Rex: a tab with the build on top and what the running app prints below it, and a tab with the code. Run by `swift-multiplatform rex`, in the app's folder.
#   open.sh <the swift-multiplatform command> <android|linux> <the app's folder>
set -euo pipefail
TOOL=$1 PLATFORM=$2 APP=$3 NAME=$(basename "$3")
command -v rex >/dev/null || { echo "Rex is not installed." >&2; exit 1; }
# Asks here which phone, if there are several, not in both panes.
[ "$PLATFORM" != android ] || "$TOOL" android pick
window=$(rex window new "$NAME" --cwd "$APP" --keep-open --json -- "$TOOL" "$PLATFORM" run)
block=$(printf %s "$window" | grep -oE 'block:[0-9a-f-]{36}' | head -1); [ -n "$block" ] || { echo "Rex opened no tab." >&2; exit 1; }
# Only Android keeps the app's words apart from the build's.
[ "$PLATFORM" != android ] || rex split -b "$block" --split=below --ratio 35 --focus=false --cwd "$APP" --label logs -- \
  "$TOOL" android logs --follow
# The code, in the terminal editor of your choice: $EDITOR, or Helix or Neovim if they are here. The build's tab stays in front.
editor=${EDITOR:-$(command -v hx || command -v nvim || true)}
if [ -n "$editor" ]; then
  start=$APP; [ ! -d "$APP/source" ] || start=$APP/source
  rex window new "$NAME code" --cwd "$APP" --focus=false -- sh -c "exec $editor \"\$0\"" "$start" >/dev/null
else echo "For a tab with the code, install an editor for the terminal (brew install helix) or set EDITOR."; fi

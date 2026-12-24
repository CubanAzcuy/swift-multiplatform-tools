#!/bin/bash
# Runs a command each time Enter is pressed.   again.sh <now|wait> <what it is> <command> …
when=$1 what=$2; shift 2
trap : INT        # Ctrl-C stops the command, not the pane
while :; do
  if [ "$when" = now ]; then
    if "$@"; then printf '\n\033[32m✓ %s\033[0m' "$what"; else printf '\n\033[31m✗ %s\033[0m' "$what"; fi
  else printf '%s' "$what"; fi
  printf '   Enter runs it\n'; when=now
  read -r _ || exit 0; clear
done

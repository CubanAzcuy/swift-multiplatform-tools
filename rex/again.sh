#!/bin/bash
# Runs a command each time Enter is pressed.   [PICK=<tool>] again.sh <now|wait> <what it is> <command> …
# With PICK, d and Enter picks another device first.
when=$1 what=$2; shift 2
trap : INT        # Ctrl-C stops the command, not the pane
while :; do
  if [ "$when" = now ]; then
    if "$@"; then printf '\n\033[32m✓ %s\033[0m' "$what"; else printf '\n\033[31m✗ %s\033[0m' "$what"; fi
  else printf '%s' "$what"; fi
  printf '   Enter runs it%s\n' "${PICK:+, d and Enter picks another device}"; when=now
  read -r key || exit 0; clear
  if [ "$key" = d ] && [ -n "${PICK:-}" ]; then "$PICK" device || when=wait; fi
done

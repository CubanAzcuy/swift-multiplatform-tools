#!/bin/bash
# Opens files from the list in the editor's pane, each in a tab of its own: micro's command line is Ctrl-E.
for file in "$@"; do rex send-key -b "$EDITOR_BLOCK" ctrl+e; rex send -b "$EDITOR_BLOCK" "tab '$file'"; rex send-key -b "$EDITOR_BLOCK" enter; done
rex focus "$EDITOR_BLOCK"

#!/bin/bash
# Watches Omarchy's current background symlink while the "asciing" theme is active
# and reloads Hyprland so asciing/hyprland.lua applies the matching shaders/<stem>.glsl.

set -u

STATE_DIR="$HOME/.local/state/omarchy/current"
THEME_NAME_FILE="$STATE_DIR/theme.name"
BG_LINK="$STATE_DIR/background"

last_bg=$(readlink -f "$BG_LINK" 2>/dev/null || true)

while inotifywait -q -e create,moved_to,modify "$STATE_DIR" >/dev/null 2>&1; do
  theme=$(cat "$THEME_NAME_FILE" 2>/dev/null || true)
  if [[ ${theme,,} != "asciing" ]]; then
    exit 0
  fi

  curr_bg=$(readlink -f "$BG_LINK" 2>/dev/null || true)
  if [[ -n $curr_bg && $curr_bg != "$last_bg" ]]; then
    last_bg="$curr_bg"
    hyprctl reload >/dev/null 2>&1 || true
  fi
done

#!/bin/bash
set -euo pipefail

THEME_DIR="$HOME/.config/omarchy/themes/asciing"

echo "Stopping Asciing wallpaper watcher..."
systemctl --user stop asciing-bg-watch.service >/dev/null 2>&1 || true
systemctl --user reset-failed asciing-bg-watch.service >/dev/null 2>&1 || true

echo "Removing hooks..."
rm -f "$HOME/.config/omarchy/hooks/theme-set.d/20-asciing-shader"
rm -f "$HOME/.config/omarchy/hooks/post-boot.d/20-asciing-shader-boot"

echo "Removing theme directory..."
rm -rf "$THEME_DIR"

CURRENT_THEME=$(cat "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null || true)
if [[ ${CURRENT_THEME,,} == "asciing" ]]; then
  echo "Asciing was active. Switch to another theme to clear the shader, e.g.:"
  echo "  omarchy theme set \"Tokyo Night\""
fi

echo "Asciing uninstalled."

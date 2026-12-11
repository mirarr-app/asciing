#!/bin/bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THEME_DIR="$HOME/.config/omarchy/themes/asciing"

if ! command -v omarchy >/dev/null 2>&1; then
  echo "Error: omarchy CLI not found. This theme requires Omarchy Linux." >&2
  exit 1
fi

if ! command -v inotifywait >/dev/null 2>&1; then
  echo "Installing inotify-tools (needed for live wallpaper-to-shader switching)..."
  omarchy pkg add inotify-tools
fi

echo "Installing Asciing theme to $THEME_DIR..."
rm -rf "$THEME_DIR"
mkdir -p "$THEME_DIR/backgrounds" "$THEME_DIR/shaders"

cp "$REPO_DIR/colors.toml" "$THEME_DIR/"
cp "$REPO_DIR/hyprland.lua" "$THEME_DIR/"
cp "$REPO_DIR/watch-bg.sh" "$THEME_DIR/"
chmod +x "$THEME_DIR/watch-bg.sh"

cp "$REPO_DIR/backgrounds/"* "$THEME_DIR/backgrounds/"
cp "$REPO_DIR/shaders/"* "$THEME_DIR/shaders/"

echo "Installing Omarchy hooks..."
omarchy hook install theme-set "$REPO_DIR/hooks/20-asciing-shader"
omarchy hook install post-boot "$REPO_DIR/hooks/20-asciing-shader-boot"

echo "Applying Asciing theme..."
omarchy theme set "Asciing"

echo ""
echo "Done! Cycle wallpapers + live ASCII shaders with Super+Ctrl+Space or:"
echo "  omarchy theme bg next"

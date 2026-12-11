# Asciing

An [Omarchy](https://omarchy.org/) theme with real-time Hyprland GLSL screen shaders that project subtle ASCII lighting effects onto your windows, synchronized with each wallpaper.

Every Hyprland override (`decoration:screen_shader`, window opacity, `debug:damage_tracking`, `debug:vfr`) is scoped strictly to this theme — switching to any other Omarchy theme resets everything back to defaults automatically.

## Included Styles

Cycle wallpapers with `Super+Ctrl+Space` or `omarchy theme bg next` — the matching shader swaps automatically:

1. **Lighthouse (`1-lighthouse-cliff-ascii-art`)** — Rotating dual Fresnel light beams from an ASCII lighthouse in the bottom-right corner, illuminating a painterly meadow-to-violet sky on the wallpaper and casting a subtle monospace ASCII grid (`. : - = + * # %`) over windows.
2. **Swamp Duck (`2-swamp-duck-ascii`)** — A tiny shaded micro-ASCII yellow duck swimming slowly across an ASCII swamp pond with delicate concentric water ripples shining through windows.
3. **Wind Meadow (`3-wind-meadow-ascii`)** — Directional 8-angle × 4-weight rotating 5×7 stroke ASCII inspired by [living-ascii](https://github.com/yusen-dev/living-ascii), with sunlit wind gusts sweeping across the meadow and windows.
4. **Green Flames (`4-green-flames-ascii`)** — Turbulent curling green ASCII flames and rising embers burning along the bottom of the screen, softly shining through the bottom of windows.
5. **Lightning Sky (`5-lightning-sky-ascii`)** — Moody midnight storm sky with brooding ASCII clouds, gentle diagonal rain, and slow-lingering random branching ASCII lightning bolts shining through windows.

## Install

> **Why not `omarchy theme install`?** Omarchy intentionally drops `hyprland.lua` from git-cloned themes (detected by `.git/`) for security. Running `install.sh` copies the theme cleanly without `.git/` and installs the wallpaper-watcher hooks.

```bash
git clone https://github.com/mirarr-app/asciing.git
cd asciing
./install.sh
```

### Requirements
- Omarchy Linux with Hyprland (`decoration:screen_shader` support)
- `inotify-tools` (installed automatically via `omarchy pkg add inotify-tools` if missing)

## Adding Your Own Wallpaper + Effect

Pair any new wallpaper in `~/.config/omarchy/themes/asciing/backgrounds/` with a shader of the same basename in `shaders/`:

```text
backgrounds/4-my-scene.png
shaders/4-my-scene.glsl
```

The watcher automatically loads `shaders/<stem>.glsl` whenever you switch to `backgrounds/<stem>.<ext>`.

## Uninstall

```bash
./uninstall.sh
```

## License

[MIT](LICENSE)

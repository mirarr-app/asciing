<h1 align="center">Asciing</h1>

<p align="center">
  An <a href="https://omarchy.org/">Omarchy</a> theme with real-time Hyprland GLSL screen shaders that project subtle ASCII lighting effects onto your windows, synchronized with each wallpaper.
</p>

<p align="center">
  <a href="./previews/lighthouse.mp4">
    <img src="./previews/lighthouse.webp" width="100%" alt="Lighthouse — rotating dual Fresnel beams casting ASCII lighting onto windows">
  </a>
  <br>
  <sub><b>1. Lighthouse</b> · Rotating dual beams revealing a painterly sky and casting monospace ASCII light across windows · <a href="./previews/lighthouse.mp4">1080p 60fps MP4</a></sub>
</p>

Every Hyprland override (`decoration:screen_shader`, window opacity, `debug:damage_tracking`, `debug:vfr`) is scoped strictly to this theme — switching to any other Omarchy theme resets everything back to defaults automatically.

## Included Styles

Cycle wallpapers with `Super+Ctrl+Space` or `omarchy theme bg next` — the matching shader swaps automatically.

<table>
  <tr>
    <td width="50%" align="center">
      <a href="./previews/duckie.mp4"><img src="./previews/duckie.webp" width="100%" alt="Swamp Duck ASCII"></a><br>
      <b>2. Swamp Duck</b> (<code>2-swamp-duck-ascii</code>)<br>
      <sub>Shaded micro-ASCII yellow duck swimming across a swamp pond with delicate ripples shining through windows · <a href="./previews/duckie.mp4">1080p MP4</a></sub>
    </td>
    <td width="50%" align="center">
      <a href="./previews/grass.mp4"><img src="./previews/grass.webp" width="100%" alt="Wind Meadow ASCII"></a><br>
      <b>3. Wind Meadow</b> (<code>3-wind-meadow-ascii</code>)<br>
      <sub>Directional 8-angle × 4-weight rotating 5×7 stroke ASCII inspired by <a href="https://github.com/yusen-dev/living-ascii">living-ascii</a> · <a href="./previews/grass.mp4">1080p MP4</a></sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <a href="./previews/flames.mp4"><img src="./previews/flames.webp" width="100%" alt="Green Flames ASCII"></a><br>
      <b>4. Green Flames</b> (<code>4-green-flames-ascii</code>)<br>
      <sub>Turbulent curling green ASCII flames and rising embers burning along the bottom of the screen and windows · <a href="./previews/flames.mp4">1080p MP4</a></sub>
    </td>
    <td width="50%" align="center">
      <a href="./previews/lightning.mp4"><img src="./previews/lightning.webp" width="100%" alt="Lightning Sky ASCII"></a><br>
      <b>5. Lightning Sky</b> (<code>5-lightning-sky-ascii</code>)<br>
      <sub>Moody midnight storm sky with brooding ASCII clouds, rain, and slow-lingering random branching lightning · <a href="./previews/lightning.mp4">1080p MP4</a></sub>
    </td>
  </tr>
</table>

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
backgrounds/6-my-scene.png
shaders/6-my-scene.glsl
```

The watcher automatically loads `shaders/<stem>.glsl` whenever you switch to `backgrounds/<stem>.<ext>`.

## Uninstall

```bash
./uninstall.sh
```

## License

[MIT](LICENSE)

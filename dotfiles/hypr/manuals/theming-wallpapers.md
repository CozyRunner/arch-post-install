# Theming & Wallpapers Manual

The desktop ships with a unified Light/Dark theming engine covering **8 curated color schemes (16 presets)** across Hyprland, Waybar, SwayNC, Rofi, Kitty, Alacritty, Hyprlock, GTK3, Fish, and Oh My Posh.

---

## 1. Switching Modes & Schemes

| Action | Shortcut / Command |
|---|---|
| Toggle Light ↔ Dark mode | `SUPER + ALT + T` or `~/.config/hypr/scripts/toggle_theme.sh` |
| Pick scheme interactively | `SUPER + SHIFT + T` or `~/.config/hypr/scripts/theme_picker.sh` |
| Re-sync all components | `~/.config/hypr/scripts/sync_theme.sh --all` |
| Preview active palette | `~/.config/hypr/scripts/preview_theme.sh` (7/8 schemes; no `default`) |
| Check sync status | `~/.config/hypr/scripts/sync_theme.sh --status` |

### Available Schemes

- `glassmorphism` (**Lumina Dark / Light**)
- `catppuccin` (**Mocha / Latte**)
- `tokyonight` (**Night / Day**)
- `gruvbox` (**Dark / Light**)
- `everforest` (**Dark / Light**)
- `nord` (**Dark / Snow Light**)
- `rose-pine` (**Main / Dawn**)
- `default` (**Default Dark / Light**)

---

## 2. How Out-of-Tree Runtime Caching Works

Theme switching writes generated runtime artifacts outside `dotfiles/` into **`~/.cache/arch-theme/`** so toggling themes never dirties tracked Git files:

- `~/.cache/theme_mode` (`dark` | `light`) & `~/.cache/theme_scheme`
- `~/.cache/arch-theme/theme.lua` — Hyprland borders/shadows/glow
- `~/.cache/arch-theme/waybar-style.css` — Waybar (`waybar -s ~/.cache/arch-theme/waybar-style.css`)
- `~/.cache/arch-theme/swaync-style.css` — SwayNC (`swaync -s ~/.cache/arch-theme/swaync-style.css`)
- `~/.cache/arch-theme/rofi-colors.rasi` — Rofi launchers (`-theme-str` override)
- `~/.cache/arch-theme/kitty-theme.conf` — Kitty (linked at `~/.config/kitty/runtime-theme.conf`, `.gitignore`d)
- `~/.cache/arch-theme/alacritty-theme.toml` — Alacritty palette copy (also copied to `.gitignore`d `~/.config/alacritty/runtime-theme.toml`)
- `~/.cache/arch-theme/hyprlock-colors.conf` — Lock screen palette
- `~/.cache/arch-theme/ohmyposh.omp.json` — Oh My Posh (`theme.json` or `latte.omp.json`)
- `~/.cache/arch-theme/fish-theme.fish` — Fish syntax/command palette (`sync_fish` also refreshes universal `fish_color_*`)
- `~/.cache/arch-theme/gtk-3.0.css` & `gtk-4.0.css` — GTK3 & GTK4/Libadwaita palettes synced to `~/.config/gtk-{3,4}.0/{gtk.css,settings.ini}`

---

## 3. Wallpapers & WonderWall

- **Local Picker (`SUPER + SHIFT + W`):** Scans `~/.config/hypr/assets/`, `~/Pictures/Wallpapers/`, `~/Pictures/wallpapers/`, `~/Pictures/WonderWall/`, and `~/.local/share/ktechpit/WonderWall/download/`.
- **WonderWall Browser (`SUPER + ALT + W`):** Opens the WonderWall 4K/UHD wallpaper browser (`~/.config/hypr/scripts/wonderwall.sh`). Clicking/applying a wallpaper updates the running `hyprpaper` v0.8+ instance over IPC and saves state out-of-tree in `~/.cache/hypr/hyprpaper-state.conf` so it persists across logins.
- CLI helpers:
  ```bash
  ~/.config/hypr/scripts/wonderwall.sh apply /path/to/wallpaper.jpg
  ~/.config/hypr/scripts/wonderwall.sh apply-latest
  ```

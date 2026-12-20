# Hyprland Desktop Configuration (Lua, 0.55+)

Modular **Hyprland 0.55+ Lua** desktop configuration with dynamic Light/Dark theming (8 schemes / 16 presets), Waybar Pro & Minimal modes, SwayNC Control Panel, WonderWall 4K wallpaper integration, and a Rofi Control Center.

> For full day-to-day guides, open the interactive manuals in `glow` (**`SUPER + K`** or **`SUPER + ALT + M`**), or read them directly below.

---

## Manuals (Single Source of Truth)

| Guide | Contents |
|---|---|
| [User Manual](manuals/user-manual.md) | Quick orientation, displays, input, window classes, notifications, recording, reloading |
| [Keybindings Reference](manuals/keybindings.md) | Every active shortcut across `core.lua`, `utilities.lua`, `media.lua`, and `personal.lua` |
| [Theming & Wallpapers](manuals/theming-wallpapers.md) | 8 schemes, out-of-tree `~/.cache/arch-theme/` caching, `hyprpaper` v0.8+ & WonderWall |
| [CLI & TUI Guide](manuals/cli-and-tui-guide.md) | `arch-postinstall`, `make` workflows, TUI apps hub (`SUPER + ALT + P`), and `glow` usage |

---

## Deployment

Deploy via the repository installer (from the root of `arch-post-install`):

```bash
./install.sh dotfiles     # Back up existing ~/.config/* and symlink dotfiles
```

To preview without modifying your system:

```bash
./install.sh -d           # Delegates to ./bin/arch-postinstall plan
```

---

## Directory Structure

```text
dotfiles/hypr/
├── hyprland.lua                # Entrypoint (loads config/* & ~/.cache/arch-theme/theme.lua)
├── hypridle.conf               # Idle timeout, media pause, hyprlock & DPMS policy
├── hyprlock.conf               # Lock screen layout (sources ~/.cache/arch-theme/hyprlock-colors.conf)
├── hyprpaper.conf              # Wallpaper daemon base config (state in ~/.cache/hypr/)
├── config/
│   ├── autostart.lua           # Startup daemons (waybar_mode.sh launch, swaync, clipse, hypridle)
│   ├── env.lua                 # Wayland, toolkit, cursor & QT environment variables
│   ├── input.lua               # Keyboard, mouse, touchpad & repeat settings
│   ├── looknfeel.lua           # Gaps, rounding, blur, shadows & animations
│   ├── monitors.lua            # Monitor layout configuration
│   ├── permissions.lua         # Hyprland compositor permissions
│   ├── programs.lua            # Default terminal, browser, file manager & launcher vars
│   ├── rules.lua               # Window & layer rules (floating-term classes, Rofi, Waybar)
│   └── keybinds/
│       ├── init.lua            # Loads keybind modules + optional user_overrides
│       ├── core.lua            # Apps, windows, focus & workspaces
│       ├── media.lua           # Volume, brightness & MPRIS playback keys
│       ├── personal.lua        # Notifications, themes, wallpapers, manuals, TUIs
│       └── utilities.lua       # Screenshots, OCR, screen recording, power & Keep Awake
├── themes/presets/             # 16 Lua theme presets (8 schemes × light/dark)
├── manuals/                    # Offline Markdown manuals rendered via glow
├── menus/                      # Structured Rofi menu JSON definitions
├── scripts/                    # 31 desktop automation, theming, capture & TUI scripts
└── assets/                     # Bundled dark/light wallpapers
```

---

## Control Center (`SUPER + D` / `SUPER + I`)

`scripts/floating_menu.sh` provides **7 functional hubs**:

1. **Appearance & Theming** — Toggle Light/Dark mode, switch **Waybar Mode** (Pro ↔ Minimal), scheme picker, local & WonderWall wallpaper pickers, preview palette, GTK settings (`nwg-look`).
2. **System Controls** — Audio, network, Bluetooth, Keep Awake, notifications.
3. **System Updates** — Pacman, AUR, and firmware update workflows.
4. **TUI Applications** — `btop`, `yazi`, `superfile`, `lazygit`, `lazydocker`, `calcure`, `tjournal`, `spm`, `wiremix`, `impala`, `bluetui`, `ncdu`.
5. **Keybindings & User Manuals** — Browse `manuals/*.md` in `glow`.
6. **Configuration & Dotfiles** — Edit Lua/JSON configs in `$EDITOR` and manage displays (`nwg-displays`).
7. **Power & Session** — Lock, suspend, reboot, shutdown, logout, and power profiles.

---

## Quick Verification & Reload

```bash
luac -p ~/.config/hypr/hyprland.lua
hyprctl reload
```

Theme changes use **`SUPER + ALT + T`** (toggle Light/Dark) or **`SUPER + SHIFT + T`** (scheme picker), writing generated artifacts to `~/.cache/arch-theme/` so tracked files stay clean. See [Theming & Wallpapers](manuals/theming-wallpapers.md) for details.

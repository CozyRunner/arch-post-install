# Waybar Configuration

Modular Waybar configuration for **Hyprland** with dynamic Light/Dark theming (8 schemes / 16 presets) and instant switching between **Pro Mode** (full info bar, 52px) and **Minimal Mode** (slim essential bar, 40px).

## File Structure

- `config.jsonc`: **Pro Mode** layout and module configuration (52px height).
- `config-minimal.jsonc`: **Minimal Mode** strict-JSON layout (40px height, validated by `jq empty` in `make lint`).
- `style.css`: Main stylesheet importing color tokens.
- `style-minimal.css`: Slim overrides appended automatically when Minimal Mode is active.
- `colors-*.css`: 16 palette files (8 schemes × light/dark) plus fallback `colors-dark.css`/`colors-light.css` and `colors.css`.
- `scripts/`: Bar helper scripts (`updates.sh`, `waybar_mode.sh`, `kb_layout.sh`, `clipboard.sh`, `cliphist.sh`, `power_menu.sh`, and optional `media.sh`).

---

## Dependencies

### Core & System
- `waybar`: Status bar binary.
- `hyprland`: Compositor providing workspace and window modules.
- `hyprlock`: Lock screen invoked from the power menu.
- `systemd` / `loginctl`: Session and power actions via `session.sh`.

### Utilities & Scripts
- `swaync`: Notification Center & DND indicator (`custom/notification`).
- `jq`: Used by `kb_layout.sh`, `updates.sh`, and strict JSON validation of `config-minimal.jsonc`.
- `pacman-contrib`: Provides `checkupdates` for Arch update counts.
- `yay`: Optional AUR update count polling in `updates.sh`.
- `rofi`: Application launcher, power menu, and `waybar_mode.sh menu`.

### Terminal Tools (Click Handlers)
- `kitty`: Terminal hosting floating tool windows (`medium-floating-term`).
- `calcure`: Calendar and tasks (clock click).
- `wiremix`: PipeWire audio mixer (`pulseaudio` click).
- `impala`: Wi-Fi manager (`network` click).
- `bluetui`: Bluetooth manager (`bluetooth` click).
- `btop`: Resource monitor (`cpu` click).
- `wireplumber`: Provides `wpctl` for volume/mute controls.

### Fonts
- **JetBrainsMono Nerd Font**: Primary monospace bar font (`style.css`).
- **Symbols Nerd Font**: Fallback glyph font for icons and indicators.

---

## Module Layout

### Pro Mode (`config.jsonc`)
- **Left**: `custom/arch`, `hyprland/workspaces`, `hyprland/window`
- **Center**: `clock`
- **Right**: `group/audio`, `pulseaudio#microphone`, `bluetooth`, `network`, `cpu`, `temperature`, `memory`, `custom/clipboard`, `hyprland/language`, `custom/keep_awake`, `battery`, `custom/notification`, `custom/power`, `group/tray`

### Minimal Mode (`config-minimal.jsonc`)
- **Left**: `custom/arch` (lightweight icon, no update-polling `exec`), `hyprland/workspaces`
- **Center**: `clock` (`{:%H:%M}`)
- **Right**: `pulseaudio`, `network`, `battery`, `custom/notification`, `custom/power`

> Note: `scripts/media.sh` is included as a standalone helper script, but no media module is enabled in `config.jsonc` or `config-minimal.jsonc` by default.

---

## Update Indicator (`custom/arch`)

In **Pro Mode**, `custom/arch` runs `~/.config/waybar/scripts/updates.sh` every 10 minutes:
- **Display**: Arch icon only on the bar; exact Arch and AUR counts appear in the tooltip.
- **Colors**: `@accent-blue` when up to date (`.updated`), orange/warning color when updates are pending.
- **Click actions**:
  - **Left-click**: Open Rofi application launcher (`app_launcher.sh`).
  - **Middle-click**: Open interactive update checker (`check_updates.sh`).
  - **Right-click**: Toggle **Pro ↔ Minimal** Waybar mode (`waybar_mode.sh toggle`).

---

## Dynamic Theming

`~/.config/hypr/scripts/sync_theme.sh` generates a standalone runtime stylesheet at **`~/.cache/arch-theme/waybar-style.css`** (combining the active palette colors, `style.css`, and — when in Minimal Mode — `style-minimal.css`) so toggling themes never modifies tracked Git files.

Waybar is launched with `-c <active-config> -s ~/.cache/arch-theme/waybar-style.css` via `waybar_mode.sh launch` (invoked from `dotfiles/hypr/config/autostart.lua`).

Supported palettes: `glassmorphism` (Lumina), `catppuccin`, `tokyonight`, `gruvbox`, `everforest`, `nord`, `rose-pine`, and `default`.

---

## Waybar Modes (Pro & Minimal)

Switch anytime between the full **Pro Mode** (`config.jsonc`, 52px height) and the slim **Minimal Mode** (`config-minimal.jsonc` + `style-minimal.css`, 40px height):

- **Right-click the Arch Linux icon** (`custom/arch`) in either mode to toggle instantly.
- **Control Center (`SUPER + D` / `SUPER + I`)**: *Appearance & Theming* → **Waybar Mode**.
- **CLI / Rofi menu**:
  ```bash
  ~/.config/waybar/scripts/waybar_mode.sh toggle   # flip pro <-> minimal
  ~/.config/waybar/scripts/waybar_mode.sh minimal  # essential modules only
  ~/.config/waybar/scripts/waybar_mode.sh pro      # full info bar (default)
  ~/.config/waybar/scripts/waybar_mode.sh menu     # Rofi mode picker
  ~/.config/waybar/scripts/waybar_mode.sh status   # print current mode
  ```

The selected mode persists in `~/.cache/waybar_mode` across logins and theme switches.

---

## Common Tasks

### Reload Waybar
Live-reload styles:
```bash
pkill -SIGUSR2 waybar
```
Restart cleanly with the active mode and cached theme stylesheet:
```bash
~/.config/waybar/scripts/waybar_mode.sh launch
```

### Validate Configs
```bash
jq empty dotfiles/waybar/config-minimal.jsonc
waybar -c "$(~/.config/waybar/scripts/waybar_mode.sh config-path)" -s ~/.cache/arch-theme/waybar-style.css
```

# Arch Hyprland Desktop User Manual

Welcome to the Arch Post-Install Hyprland desktop environment (targeting Hyprland 0.55+ Lua configuration under `~/.config/hypr/`).

---

## 1. Quick Orientation

- **Primary terminal:** `kitty` (`SUPER + Q`) · **Secondary terminal:** `alacritty` (`SUPER + RETURN`)
- **Shell & Prompt:** `fish` with `oh-my-posh` (`theme.json` in dark mode, `latte.omp.json` in light mode)
- **App Launcher:** Rofi (`SUPER + SPACE` or `SUPER + R`) with Recent Apps tracking
- **Control Center:** Floating Settings Menu (`SUPER + D` or `SUPER + I`) for Appearance, Controls, System Updates, TUI Apps, Manuals, Configs, and Power
- **Status Bar:** Waybar at top with **Pro Mode** (full info bar) and **Minimal Mode** (slim 40px essential bar — Arch icon, workspaces, compact clock, audio icon, network icon, battery, notifications, power). Right-click the Arch Linux icon (or use Control Center *Appearance & Theming › Waybar Mode*) to toggle modes, or run `~/.config/waybar/scripts/waybar_mode.sh [pro|minimal|toggle|menu]`.

---

## 2. Displays, Input & Window Rules

- **Monitors:** Configure multi-monitor layouts visually using **`nwg-displays`** (`SUPER + D` → *Configuration & Dotfiles › Display Setup*) or edit `~/.config/hypr/config/monitors.lua`.
- **Keyboard, Mouse & Touchpad:** Configured in `~/.config/hypr/config/input.lua` (tap-to-click, natural scroll, repeat rate, layouts).
- **Floating Terminal Classes** (defined in `~/.config/hypr/config/rules.lua`):
  - `floating-term` (`650×450`) — quick system update & status dialogs
  - `medium-floating-term` (`850×650`) — About PC, plus Waybar click launchers (Calcure, Impala, Bluetui, Btop)
  - `large-floating-term` (`1000×750`) — Control Center TUIs (Calcure, Impala, Bluetui, SPM, Yazi, Lazygit, Btop), config editing, and `glow` manuals

---

## 3. Notifications, Clipboard & Power

- **Notifications (`swaync`):** Click the top-right bell icon or press `SUPER + N` to toggle the Control Center panel (includes DND switch, MPRIS controls, volume/brightness sliders, and quick utilities).
- **Clipboard History (`clipse`):** Daemon starts on login (`clipse -listen`). Press `SUPER + V` to search/paste past text & image entries, or middle/right-click the Waybar clipboard icon for quick wipe/menu actions.
- **Keep Awake (`keep_awake.sh`):** Press `SUPER + ALT + A` or click the coffee-cup Waybar icon to block sleep, suspend, and lid-close actions for a timed duration (`systemd-inhibit`; screen lock and DPMS display sleep remain active).
- **Power Profiles (`powerprofilesctl`):** Switch between `performance`, `balanced`, and `power-saver` from Control Center (`Power & Session › Power Profile`).
- **Idle & Screen Lock:** `hypridle` pauses active media players via `playerctl -a pause`, locks with `hyprlock` (`SUPER + L`), and manages display sleep.

---

## 4. Screenshots, OCR & Screen Recording

- **Screenshots (`screenshot.sh`):** Region (`Print` / `SUPER + SHIFT + S`), window (`ALT + Print`), monitor (`SHIFT + Print`), full desktop (`CTRL + Print`), or interactive Rofi menu (`SUPER + Print`). Captures copy to Wayland clipboard and notify with quick preview/actions.
- **Screen Text Extraction / OCR (`ocr_extract.sh`):** Select any screen area (`SUPER + SHIFT + O`) to extract text via `tesseract` straight into the clipboard.
- **Screen Recording (`screenrecord.sh`):** Powered by `gpu-screen-recorder`. Start area (`SUPER + SHIFT + R`), screen (`SUPER + CTRL + R`), or menu (`SUPER + ALT + R`).

---

## 5. Editing & Reloading Configurations

Every config lives in `~/.config/hypr/` (symlinked to `dotfiles/hypr/` in the repository):

1. Open Control Center (`SUPER + D`) → **Configuration & Dotfiles** to open any Lua/JSON module directly in `nvim`.
2. Verify Lua syntax and reload live:
   ```bash
   luac -p ~/.config/hypr/hyprland.lua
   hyprctl reload
   ```
3. To view this or any other manual from any terminal:
   ```bash
   glow -p ~/.config/hypr/manuals/user-manual.md
   glow ~/.config/hypr/manuals
   ```

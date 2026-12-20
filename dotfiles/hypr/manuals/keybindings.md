# Hyprland Keybindings Reference

All active shortcuts across `~/.config/hypr/config/keybinds/` (`core.lua`, `utilities.lua`, `media.lua`, `personal.lua`).

> Tip: Press **`SUPER + K`** anytime to open this guide in `glow`, or **`SUPER + ALT + M`** to browse all manuals. Paths below are under `~/.config/hypr/scripts/`. Note: `config/user.yaml` overrides can replace defaults.

---

## Core Applications & Launchers

| Shortcut | Action | Target / Script |
|---|---|---|
| `SUPER + RETURN` | Launch secondary terminal | `alacritty` |
| `SUPER + Q` | Launch primary terminal | `kitty` |
| `SUPER + R` or `SUPER + SPACE` | Application Launcher (Rofi) | `app_launcher.sh` |
| `SUPER + D` or `SUPER + I` | Hyprland Control Center | `floating_menu.sh` |
| `SUPER + E` | File Manager | `nautilus` |
| `SUPER + B` | Web Browser | `chromium` |
| `SUPER + V` | Clipboard History (Clipse) | `clipboard.sh` |
| `CTRL + SHIFT + Escape` | System Monitor (`btop`) | `kitty -e btop` |

---

## Manuals, Themes & Personal Tools

| Shortcut | Action | Target / Script |
|---|---|---|
| `SUPER + K` | Keybindings Guide (`glow`) | `manuals.sh keybindings` |
| `SUPER + ALT + M` | Manuals & Guides Menu | `manuals.sh menu` |
| `SUPER + ALT + T` | Toggle Dark / Light Mode | `toggle_theme.sh` |
| `SUPER + SHIFT + T` | Theme Scheme Picker | `theme_picker.sh` |
| `SUPER + SHIFT + W` | Local Wallpaper Picker | `wallpaper_picker.sh` |
| `SUPER + ALT + W` | WonderWall 4K Browser | `wonderwall.sh` |
| `SUPER + SHIFT + G` | GTK Theme & Icon Settings | `nwg-look` |
| `SUPER + N` / `SUPER + SHIFT + N` | Notification Center | `notification_center.sh toggle` |
| `SUPER + SHIFT + P` | Package Manager (SPM) | `spm.sh` |
| `SUPER + ALT + P` | TUI Applications Hub | `tui_app.sh menu` |
| `SUPER + ALT + A` | Keep Awake Menu | `keep_awake.sh menu` |
| `SUPER + ALT + C` | Calendar & Tasks (`calcure`) | `kitty -e calcure` |
| `SUPER + SHIFT + J` | Terminal Journal (`tjournal`) | `kitty -e tjournal` |

---

## Window Management & Layouts

| Shortcut | Action |
|---|---|
| `SUPER + C` or `ALT + F4` | Close active window cleanly |
| `CTRL + SUPER + F4` | Close active window (Windows-style) |
| `SUPER + SHIFT + C` | Force-kill active window (`window.kill`) |
| `SUPER + SHIFT + V` | Toggle floating mode |
| `SUPER + T` | Pin floating window across workspaces |
| `SUPER + BackSpace` | Center floating window |
| `SUPER + F` | Toggle true fullscreen |
| `SUPER + ALT + F` | Toggle maximized state |
| `SUPER + ALT + Up` / `Down` | Set / unset maximized state |
| `SUPER + P` | Toggle pseudotile (`dwindle`) |
| `SUPER + J` | Toggle split orientation (`togglesplit`) |
| `CTRL + ALT + Delete` | Emergency close all open windows |

### Mouse Controls

- **`SUPER + Left Click Drag`** — Move window
- **`SUPER + Right Click Drag`** — Resize window

---

## Navigation, Focus & Workspaces

| Shortcut | Action |
|---|---|
| `SUPER + Arrow Keys` | Move focus (`Left`, `Right`, `Up`, `Down`) |
| `SUPER + SHIFT + Arrow Keys` | Move active window in direction |
| `ALT + Tab` / `ALT + SHIFT + Tab` | Cycle next / previous window |
| `SUPER + Tab` | Cycle next window & bring to top |
| `SUPER + 0..9` | Switch to workspace `1..10` (`0` = workspace `10`) |
| `SUPER + SHIFT + 0..9` | Move active window to workspace `1..10` |
| `CTRL + SUPER + Left` / `Right` | Previous / next non-empty workspace |
| `CTRL + SUPER + D` | Jump to first empty workspace |
| `SUPER + S` | Toggle `magic` scratchpad workspace |
| `SUPER + SHIFT + X` | Move active window to `magic` scratchpad |
| `SUPER + Mouse Wheel` | Scroll through workspaces |

---

## Screenshots, OCR & Screen Recording

| Shortcut | Action |
|---|---|
| `Print` or `SUPER + SHIFT + S` | Capture selected region (saves file + copies to clipboard) |
| `ALT + Print` | Capture active window |
| `SHIFT + Print` | Capture active monitor |
| `CTRL + Print` | Capture all monitors |
| `SUPER + Print` | Open interactive Screenshot menu |
| `SUPER + SHIFT + O` | OCR text from selected screen region |
| `SUPER + CTRL + O` | OCR text from full screen |
| `SUPER + ALT + O` | OCR text from active window |
| `SUPER + ALT + Print` | Open interactive OCR menu |
| `SUPER + SHIFT + R` | Record selected region (`gpu-screen-recorder`) |
| `SUPER + CTRL + R` | Record entire screen |
| `SUPER + ALT + SHIFT + R` | Record active display |
| `SUPER + ALT + S` | Stop active screen recording |
| `SUPER + ALT + R` | Open interactive Screen Recording menu |

---

## Session, Hardware & Media Controls

| Shortcut | Action |
|---|---|
| `SUPER + L` | Lock screen (`hyprlock`) |
| `SUPER + Escape` | Open Power Menu |
| `SUPER + SHIFT + Q` | Logout Hyprland session |
| `SUPER + F1` / `SUPER + F2` | Brightness down / up (`-5%` / `+5%`) |
| `SUPER + F5` | Firmware update check (`fwupdmgr`) |
| `XF86AudioRaiseVolume` / `LowerVolume` | Adjust volume (`wpctl`, `+5%` / `-5%`) |
| `XF86AudioMute` / `AudioMicMute` | Mute speaker / microphone |
| `XF86MonBrightnessUp` / `Down` | Display brightness `+5%` / `-5%` |
| `XF86AudioPlay` / `Pause` / `Next` / `Prev` | Media playback control (`playerctl`) |

---

## Customizing Your Keybindings

Override user bindings safely in `config/user.yaml` without editing tracked Lua files:

```bash
~/.config/hypr/scripts/generate_user_bindings.sh --dry-run
~/.config/hypr/scripts/generate_user_bindings.sh
hyprctl reload
```

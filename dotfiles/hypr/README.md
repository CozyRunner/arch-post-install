<!-- markdownlint-disable -->
# 🖥️ Hyprland Dotfiles

A personal Hyprland configuration with a clean, minimal aesthetic featuring smooth animations, a teal/cyan accent color scheme, and a powerful floating quick-settings menu.

![Hyprland Desktop](.github/screenshots/desktop.png)

---

## 📦 Requirements

### Essential

| Package | Purpose |
|---------|---------|
| [Hyprland](https://github.com/hyprwm/Hyprland) | Wayland compositor |
| [Waybar](https://github.com/Alexays/Waybar) | Status bar |
| [Rofi](https://github.com/lbonn/rofi) | App launcher & menus |
| [SwayNC](https://github.com/ErikReider/SwayNotificationCenter) / [Dunst](https://github.com/dunst-project/dunst) | Notification center & daemon |
| [Hyprpaper](https://github.com/hyprwm/hyprpaper) | Wallpaper daemon |
| [Hypridle](https://github.com/hyprwm/hypridle) | Idle daemon |
| [Hyprlock](https://github.com/hyprwm/hyprlock) | Screen locker |

### Programs

| Program | Purpose |
|---------|---------|
| `kitty` | Terminal emulator |
| `nautilus` | File manager |
| `chromium` | Web browser |
| `brightnessctl` | Backlight control |
| `wpctl` | Audio control (WirePlumber) |
| `playerctl` | Media player control |
| `grimblast` | Screenshot utility |
| `tesseract` | Optical character recognition (OCR text extraction) |
| `jq` | JSON processor (used by scripts) |
| `nwg-look` | GTK configuration & theme editor |
| `fastfetch` | System info (optional, for About PC) |
| `polkit-kde-authentication-agent-1` | Authentication agent |

### Fonts

- **JetBrainsMono Nerd Font** — used across rofi, waybar, and terminal

### Install all (Arch Linux)

```bash
sudo pacman -S hyprland waybar rofi-wayland dunst hyprpaper hypridle hyprlock \
    kitty nautilus chromium brightnessctl wireplumber playerctl grimblast jq fastfetch \
    ttf-jetbrains-mono-nerd polkit-kde-agent
```

---

## 🚀 Installation

```bash
# Backup existing config
mv ~/.config/hypr ~/.config/hypr.bak

# Clone repository
git clone https://github.com/sachinksamad1/hyprland-dotfiles.git ~/.config/hypr

# Restart Hyprland (or log out and back in)
hyprctl reload
```

---

## 📁 Configuration Structure

```
hypr/
├── hyprland.lua               # Main entry point (Lua)
├── theme.lua                  # Active theme colors (dynamically linked/copied)
│
├── config/                    # Core configuration modules
│   ├── monitors.lua           # Display/monitor configuration
│   ├── programs.lua           # Default programs (terminal, menu, browser)
│   ├── env.lua                # Environment variables (GTK, QT, cursor)
│   ├── autostart.lua          # Startup applications & lifecycle hooks
│   ├── looknfeel.lua          # Gaps, borders, animations, blur, shadows
│   ├── input.lua              # Keyboard, mouse, and touchpad settings
│   ├── rules.lua              # Window and layer rules
│   ├── permissions.lua        # Permission rules
│   │
│   └── keybinds/              # Modular keybindings directory
│       ├── init.lua           # Keybindings loader
│       ├── core.lua           # Workspaces, navigation, windows, apps
│       ├── media.lua          # Volume, mic, brightness, player controls
│       ├── utilities.lua      # Power menu, screenshots, maintenance
│       └── personal.lua       # Personal shortcuts (calcure, tjournal)
│
├── themes/                    # Theme system
│   └── presets/               # Theme preset definitions (8 dual-mode families)
│       ├── catppuccin-dark.lua / catppuccin-light.lua
│       ├── tokyonight-dark.lua / tokyonight-light.lua
│       ├── gruvbox-dark.lua    / gruvbox-light.lua
│       ├── everforest-dark.lua / everforest-light.lua
│       ├── nord-dark.lua       / nord-light.lua
│       ├── rose-pine-dark.lua  / rose-pine-light.lua
│       ├── glassmorphism-dark.lua / glassmorphism-light.lua
│       ├── dark.lua            # Default dark mode colors
│       └── light.lua           # Default light mode colors
│
├── hyprpaper.conf             # Wallpaper configuration (hyprlang)
├── hypridle.conf              # Idle timeouts and actions (hyprlang)
├── hyprlock.conf              # Lock screen layout and style (hyprlang)
│
├── scripts/                   # Automation scripts
│   ├── floating_menu.sh       # ⚡ Quick Settings floating menu
│   ├── notification_center.sh # 󰂚 Notification Center controller & theme sync (SwayNC/Dunst)
│   ├── screenrecord.sh        # 󰑋 GPU Screen Recorder controller
│   ├── screenshot.sh          # 󰄀 Screenshot Tool controller
│   ├── toggle_theme.sh        # 🌗 Light/Dark theme toggle
│   ├── theme_picker.sh        # 󰸉 Desktop theme scheme picker
│   ├── wallpaper_picker.sh    # 🖼️ Wallpaper picker with image previews
│   ├── wonderwall.sh          # 󰖟 WonderWall browser launcher & hyprpaper sync
│   ├── power_profile.sh       # 󰾅 Power profile switcher (powerprofilesctl)
│   ├── update_arch.sh         # 📦 System update (pacman -Syu)
│   ├── os_age.sh              # 󰸗 System installation age calculator
│   └── about_pc.sh            # 💻 System information display
│
└── assets/                    # Wallpapers and images
    ├── Arch-Dark.png
    ├── Arch-Light.png
    └── wallpaper.jpg
```

---

## ⚡ Floating Quick Settings Menu (Control Center)

A rofi-powered control center organized into **5 functional category hubs** with breadcrumb (`← Back`) navigation, accessible with a single keybinding.

### Launch

```
Super + D / Super + I
```

### Menu Structure & Hubs

| Category Hub | Icon | Contents & Tools | Implementation |
|--------------|------|-------------------|----------------|
| **Appearance & Theming** | 🎨 | Light/Dark Toggle, Theme Scheme Picker, Wallpaper Grid, GTK (nwg-look) | `toggle_theme.sh`, `theme_picker.sh`, `wallpaper_picker.sh`, `nwg-look` |
| **Quick Controls & Devices** | 📡 | Notification Center (SwayNC), Screen Recorder, Wi-Fi (Impala), Bluetooth (Bluetui), Audio Mixer (WireMix), Clipboard History | `notification_center.sh`, `screenrecord.sh`, `impala`, `bluetui`, `wiremix`, `clipboard.sh` |
| **System & Maintenance** | 📦 | Package Manager (SPM), Update Checker, Arch pacman update, AUR update, Device Firmware, Disk Analyzer (ncdu), About This PC | `spm.sh`, `check_updates.sh`, `update_arch.sh`, `aur_update.sh`, `firmware_update.sh`, `ncdu`, `about_pc.sh` |
| **TUI Applications** | 💻 | Interactive visual tools: SPM, btop, lazygit, lazydocker, Yazi, Calcure, tui-journal, posting, wiremix, impala, bluetui | `tui_app.sh`, `spm.sh` in floating terminal windows |
| **Configuration & Dotfiles** |  | Input/Touchpad, Core Keybindings, Utility Bindings, Monitors, Hypridle, Hyprlock, SwayNC | Config editors via `nvim` in floating terminals |
| **Power & Session** |  | Lock Session, Suspend, Reboot, Power Off, Logout | `session.sh` (delegates to `loginctl`, `systemctl`, `hyprlock`) |

### How It Works

The menu is rendered by `rofi` in dmenu mode using a custom glassmorphic theme (`~/.config/rofi/floating-menu.rasi`). Each category hub provides a dedicated submenu with a **`󰌍  Back to Main Menu`** breadcrumb:

```
Super + D / Super + I  →  rofi (floating-menu.rasi)
                           ├─ 🎨 Appearance & Theming     →  Theme · Scheme · Wallpapers · GTK · Preview
                           ├─ 📡 Quick Controls & Devices →  Notifications · Wi-Fi · Bluetooth · Audio · Clips
                           ├─ 📦 System & Maintenance     →  SPM · Updates (Arch, AUR, Firmware) · ncdu · About PC
                           ├─ 💻 TUI Applications         →  SPM · btop · lazygit · lazydocker · yazi · calcure
                           ├─  Configuration & Dotfiles  →  Keybinds · Monitors · Input · Rules · Daemons
                           └─  Power & Session           →  Lock · Suspend · Reboot · Power Off · Logout
```

Terminal-based actions spawn a **floating kitty window** (classes `floating-term`, `medium-floating-term`, or `large-floating-term`) that is automatically floated, centered, and sized via window rules in `rules.lua`.

---

### 🌗 Theme Toggle — `toggle_theme.sh`

Switches the full desktop between light and dark mode. The menu dynamically detects the current theme and shows the target state (e.g., "Toggle Theme → Light").

**What gets switched:**

| Component | Dark | Light |
|-----------|------|-------|
| GTK color scheme | `prefer-dark` | `prefer-light` |
| GTK theme | `Adwaita-dark` | `Adwaita` |
| Hyprland borders | Teal/cyan gradient | Blue gradient |
| Waybar stylesheet | `colors-dark.css` | `colors-light.css` |
| Wallpaper | `Arch-Dark.png` | `Arch-Light.png` |
| SwayNC (if running) | Reloaded | Reloaded |

**Flow:**

```
1. Read current scheme via gsettings
2. Apply opposite GTK settings
3. Copy theme preset → theme.conf
4. Apply border colors via hyprctl
5. Swap waybar color stylesheet → reload waybar
6. Set wallpaper via hyprpaper (`wallpaper` / `reload`)
7. Send desktop notification
```

---

### 🖼️ Wallpaper Picker — `wallpaper_picker.sh`

A visual wallpaper browser with **image thumbnail previews** displayed in a 4-column grid.

**Scan directories:**

- `~/Pictures/wallpapers/`
- `~/Pictures/Wallpapers/`
- `~/.config/hypr/assets/`

**Supported formats:** `.jpg`, `.jpeg`, `.png`, `.webp`

**How preview works:**

The script uses rofi's icon protocol to embed image thumbnails directly into each menu entry:

```bash
# Each entry sent to rofi follows this format:
"filename\0icon\x1f/full/path/to/image"
```

Rofi renders these as 200×200px thumbnails using the `wallpaper-picker.rasi` theme, which defines a grid layout with large icon elements.

**After selection:**

1. Applies the wallpaper immediately via `hyprctl hyprpaper wallpaper` (hyprpaper v0.8+)
2. Persists the choice to `~/.cache/hypr/hyprpaper-state.conf` (sourced by `hyprpaper.conf`)
3. Sends a desktop notification confirming the change

---

### 📦 System Update — `update_arch.sh`

Runs a full Arch Linux system update (`pacman -Syu`) inside a styled floating terminal.

**Features:**

- Color-coded terminal output with status headers
- `--noconfirm` flag for non-interactive updates
- Desktop notification on success or failure
- Press Enter to close when done

**Opens in:** Floating kitty terminal (`650×450`, centered)

---

### 💻 About This PC — `about_pc.sh`

Displays detailed system information in a styled floating terminal panel with Nerd Font icons.

**Information displayed:**

| Field | Source |
|-------|--------|
| OS | `/etc/os-release` |
| OS Age | `/var/log/pacman.log` / root creation time (`os_age.sh`) |
| Kernel | `uname -r` |
| Resolution | `hyprctl monitors` |
| DE | `hyprctl version` |
| Shell | `$SHELL` |
| Packages | `pacman -Q \| wc -l` |
| CPU | `lscpu` |
| GPU | `lspci` |
| RAM | `free -h` |
| Disk | `df -h /` |
| Uptime | `uptime -p` |
| Hostname | `hostnamectl` |

**Opens in:** Floating kitty terminal (`650×450`, centered)

---

## ⌨️ Keybindings

### Core & Utilities (config/keybinds/core.lua, utilities.lua)

| Keybind | Action |
|---------|--------|
| `Super + Q` | Open terminal (kitty) |
| `Alt + F4` / `Super + C` | Close active window |
| `Ctrl + Shift + Escape` | Open Task Manager (btop) |
| `Super + Escape` | Power & Session Menu (`power_menu.sh`) |
| `Super + Shift + Q` | Logout Session (`session.sh logout`) |
| `Ctrl + Alt + Delete` | Emergency Close All Windows |
| `Super + E` | Open file manager (Explorer) |
| `Super + R` | Application Launcher (`app_launcher.sh`) |
| `Super + I` | Quick Settings menu |
| `Super + V` | Clipboard history |
| `Super + Alt + Up` | Maximize active window |
| `Super + Alt + Down` | Restore / unmaximize window |
| `Super + F` | Fullscreen |
| `Super + Shift + V` | Toggle floating mode |
| `Super + T` | Pin window |
| `Super + Backspace` | Center window |
| `Super + Space` | Application Launcher (`app_launcher.sh` — Recent & All Apps) |
| `Super + P` | Pseudo-tile (dwindle) |
| `Super + J` | Toggle split (dwindle) |
| `Super + S` | Toggle special workspace (scratchpad) |
| `Super + Shift + X` | Move window to special workspace |
| `Super + L` | Lock screen (`hyprlock`) |
| `Alt + Tab` / `Alt + Shift + Tab` | Switch active windows (forward/reverse) |
| `Super + Tab` | Task View / Cycle windows |
| `Super + 1-0` | Switch workspace |
| `Super + Shift + 1-0` | Move window to workspace |
| `Super + Arrow` | Move focus (left/right/up/down) |
| `Super + Shift + Arrow` | Move active window position |
| `Super + Mouse` | Drag to move/resize window |

### 🪟 Windows Virtual Desktops & Controls

| Keybind | Action |
|---------|--------|
| `Ctrl + Super + Left` | Switch to previous virtual desktop |
| `Ctrl + Super + Right` | Switch to next virtual desktop |
| `Ctrl + Super + D` | Create / switch to new empty virtual desktop |
| `Ctrl + Super + F4` | Close active window / desktop task |

### Personal & Tools (config/keybinds/personal.lua)

| Keybind | Action |
|---------|--------|
| `Super + Return` | Open terminal |
| `Super + B` | Open browser |
| `Super + Shift + P` | Package Manager (SPM - Simple Package Manager) |
| `Super + Alt + P` | TUI Applications Hub Menu |
| `Super + K` | Keybindings Guide (`glow`, `manuals.sh keybindings`) |
| `Super + Alt + M` | User Manuals & Guides Menu (`manuals.sh menu`) |
| `Super + Alt + A` | Keep Awake Duration Menu (Rofi) |
| `Super + Alt + C` | Calendar & Tasks (calcure) |
| `Super + Shift + J` | TUI Journal (tui-journal) |
| `Super + Shift + G` | GTK Configuration Tool (`nwg-look`) |
| `Super + N` / `Super + Shift + N` | **Toggle Notification Center** |
| `Super + Alt + T` | Toggle theme (light/dark) |
| `Super + Shift + T` | Theme Scheme picker |
| `Super + D` / `Super + I` | **Quick Settings menu** |
| `Super + Alt + F` | Maximize (monocle) |
| `Super + F1` | Brightness down |
| `Super + F2` | Brightness up |

### Screenshots

| Keybind | Action |
|---------|--------|
| `Print` / `Super + Shift + S` | Snipping Tool / Selection area → clipboard + file |
| `Alt + Print` | Select & capture specific application window |
| `Shift + Print` | Capture active display where cursor is positioned |
| `Ctrl + Print` | Capture entire screen (all connected displays) |
| `Super + Print` | Interactive Screenshot Tool menu (Rofi) |
| *Notification Center* | Integrated Tab Controls: Screenshot tab (`Entire Screen`, `Active Display`, `Selection Area`, `App Window`, `Screenshot Menu`) |

### Text Extraction (OCR / Snipping)

| Keybind | Action |
|---------|--------|
| `Super + Shift + O` | Extract text from selected region (OCR Area) → clipboard |
| `Super + Ctrl + O` | Extract text from entire screen (OCR Screen) → clipboard |
| `Super + Alt + O` | Extract text from active focused window (OCR Window) → clipboard |
| `Super + Alt + Print` | Interactive Text Extraction (OCR) menu (Rofi) |
| *Notification Center* | Quick-Action Grid (`󰚢 OCR Text`) & Dedicated Tools Tab (`󰚢 OCR Tool` dropdown) |
| *Control Center* | `Super + D` / `Super + I` → Quick Controls → 󰚢 Extract Text (OCR) |

### Screen Recording (GPU Screen Recorder)

| Keybind | Action |
|---------|--------|
| `Super + Shift + R` | Record selection area |
| `Super + Ctrl + R` | Record entire screen (all monitors) |
| `Super + Alt + Shift + R` | Record active display (cursor monitor) |
| `Super + Alt + S` | Stop active screen recording session |
| `Super + Alt + R` | Interactive Screen Recording menu (Rofi) |
| *Notification Center* | Integrated Tab Controls: Screen Recorder tab (`Entire Screen`, `Active Display`, `Selection Area`, `App Window`, `Stop Recording`, `Recording Menu`) |

### Keep Awake (System Sleep Inhibitor)

Temporarily prevents system sleep/suspend without modifying permanent power settings or disabling monitor idle DPMS sleep:

| Keybind / Trigger | Action |
|-------------------|--------|
| `Super + Alt + A` | Interactive Keep Awake Duration Menu (Rofi) |
| *Waybar* | Left-click: Open duration menu · Right-click: Quick toggle |
| *Notification Center* | Dedicated Tools Tab (`󰅶 Awake` dropdown: 30m, 1h, 2h, Off, Custom) |
| *Control Center* | `Super + D` / `Super + I` → Quick Controls / Power & Session → 󰅶 Keep System Awake |
| `keep_awake.sh on [dur]` | CLI activate with duration (e.g. `15m`, `30m`, `1h`, `2h`, `4h`) |
| `keep_awake.sh off` | CLI manual restore / disable inhibitor |
| `keep_awake.sh status` | CLI query active state and remaining countdown |


### Media (media.conf)

| Keybind | Action |
|---------|--------|
| `Volume Up/Down` | Adjust volume |
| `Volume Mute` | Toggle mute |
| `Mic Mute` | Toggle microphone |
| `Brightness Up/Down` | Adjust brightness |
| `Media Play/Pause` | Play/pause |
| `Media Next/Prev` | Next/previous track |

---

## 🎨 Rofi Themes

Custom rofi themes live in `~/.config/rofi/`:

| Theme | Purpose |
|-------|---------|
| `launcher.rasi` | Modern Application Launcher (640px, Recent Apps & All Apps view) |
| `modern.rasi` | General-purpose launcher (600px, vertical list) |
| `floating-menu.rasi` | Quick Settings menu (380px, glassmorphic cards) |
| `wallpaper-picker.rasi` | Wallpaper grid (60% width, 4-column, 200px thumbnails) |
| `spotlight.rasi` | macOS Spotlight-style launcher |
| `launchpad.rasi` | macOS Launchpad-style grid |
| `theme-picker.rasi` | Theme selection menu |

---

## 🪟 Window Rules

Key floating rules defined in `windowrules.conf`:

| Class / Pattern | Rule |
|-----------------|------|
| `floating-term` | Float, 650×450, centered — used by Quick Settings sub-panels |
| `pavucontrol`, `blueman-manager`, `nm-*`, `nwg-look` | Float (nwg-look: 850×600) |
| `imv`, `mpv`, `feh` | Float (feh: 1000×600) |
| `nautilus`, `thunar` | Float, 1000×600 |
| File dialogs (Open/Save) | Float, 800×500 |
| All floating windows | Auto-centered |


---

## 🎭 Customization

### Theme Schemes

| Theme Scheme | Dark Variant | Light Variant | Vibe & Aesthetics |
|--------------|--------------|---------------|-------------------|
| **Catppuccin** | Catppuccin Macchiato / Mocha | Catppuccin Latte | Soothing pastel palette with high contrast and cozy aesthetic. |
| **Tokyo Night** | Tokyo Night Storm / Night | Tokyo Night Day | High-contrast neon blues, purples, and crisp whites. Modern synthwave aesthetic. |
| **Gruvbox** | Gruvbox Dark (Hard / Medium) | Gruvbox Light | Retro, warm, earthy tones with distinctive yellows and oranges. Very easy on the eyes. |
| **Everforest** | Everforest Dark | Everforest Light | Natural, muted greens and soft earthy background tones. Clean and soothing. |
| **Nord / Snow** | Nord Dark | Nord Light (Nord Light/Snow) | Cool, arctic ice blues and slate grays. Minimalist and clean. |
| **Rose Pine** | Rosé Pine (Main) | Rosé Pine Dawn | Pastel, dreamy, soft pink and lavender tones. |

### Theme Colors

Edit `themes/dark.conf` or `themes/light.conf`, then toggle with `Super + N`:

```bash
general {
    col.active_border   = rgba(2eb398ff) rgba(42ffd6ff) 45deg
    col.inactive_border = rgba(1e2024aa)
}
```

### Wallpapers

Drop images into any of these directories (or browse & download 4K wallpapers using **WonderWall** via `Super + Alt + W` or `Super + D` → **WonderWall**):

```
~/Pictures/wallpapers/
~/Pictures/Wallpapers/
~/Pictures/WonderWall/
~/.local/share/ktechpit/WonderWall/download/
~/.config/hypr/assets/
```

Then open the picker with `Super + Shift + W` (or `Super + D` → **Change Wallpaper**), or run `~/.config/hypr/scripts/wonderwall.sh apply-latest` to immediately apply your newest WonderWall download with `hyprpaper`.

### Default Programs

Edit `programs.conf`:

```bash
$terminal    = kitty
$fileManager = nautilus
$menu        = rofi -show drun
$browser     = chromium
```

---

## 🔧 Troubleshooting

### Floating menu doesn't open

```bash
# Check if scripts are executable
ls -la ~/.config/hypr/scripts/

# Make them executable if needed
chmod +x ~/.config/hypr/scripts/*.sh

# Test directly
~/.config/hypr/scripts/floating_menu.sh
```

### Wallpaper picker shows no images

```bash
# Check wallpaper directories exist and have images
ls ~/Pictures/wallpapers/ ~/Pictures/Wallpapers/ ~/.config/hypr/assets/

# Test the picker script directly
~/.config/hypr/scripts/wallpaper_picker.sh
```

### Theme toggle not working

```bash
# Check current color scheme
gsettings get org.gnome.desktop.interface color-scheme

# Verify theme files exist
ls ~/.config/hypr/themes/
# Should show: dark.conf  light.conf

# Test toggle directly
~/.config/hypr/scripts/toggle_theme.sh
```

### Waybar not starting / not reloading

```bash
# Restart waybar
pkill waybar && waybar &

# Force reload after theme switch
pkill -SIGUSR2 waybar
```

---

## 📜 Credits

- [Hyprland](https://github.com/hyprwm/Hyprland) — Wayland compositor
- [Hyprland Wiki](https://wiki.hyprland.org/) — Configuration reference
- [awesome-hyprland](https://github.com/hyprland-community/awesome-hyprland) — Community resources
- [Nerd Fonts](https://www.nerdfonts.com/) — Icon glyphs

## 📄 License

MIT License — feel free to use and modify.

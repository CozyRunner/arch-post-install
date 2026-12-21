# Arch Linux Post-Installation Workbench

<div align="center">
  <img src="assets/banner-light.png" width="400" alt="Light Theme Banner">
  <img src="assets/banner-dark.png" width="400" alt="Dark Theme Banner">
</div>

A highly modular, automated, and visually polished Arch Linux post-installation framework. Transforms a fresh Arch install into a production-ready **Hyprland** workstation with curated aesthetics and a centralized theming engine.

<div align="center">

[![Hyprland](https://img.shields.io/badge/DE-Hyprland-blue?style=for-the-badge&logo=hyprland)](https://hyprland.org)
[![Arch Linux](https://img.shields.io/badge/OS-Arch%20Linux-blue?style=for-the-badge&logo=arch-linux)](https://archlinux.org)
[![Shell](https://img.shields.io/badge/Shell-Bash%20%26%20Fish-orange?style=for-the-badge&logo=gnu-bash)](https://www.gnu.org/software/bash/)
[![Editor](https://img.shields.io/badge/Editor-Neovim-green?style=for-the-badge&logo=neovim)](https://neovim.io)
[![Theme](https://img.shields.io/badge/Theme-Glassmorphism%20%2F%208%20Schemes-indigo?style=for-the-badge)](dotfiles/hypr/manuals/theming-wallpapers.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg?style=for-the-badge)](https://opensource.org/licenses/MIT)

</div>

---

<a id="table-of-contents"></a>
## Table of Contents

- [Features](#features)
- [How it Works](#how-it-works)
- [Validation & System Health](#validation--system-health)
- [Requirements](#requirements)
- [Quick Start](#quick-start)
- [Usage](#usage)
- [File Structure](#file-structure)
- [Theming System](#theming-system)
- [Keybindings](#keybindings)
- [Included Stack](#included-stack)
- [Troubleshooting](#troubleshooting)
- [Customization](#customization)
- [Contributing](#contributing)
- [License](#license)
- [Credits](#credits)

---

## Features

| Feature | Description |
|:---:|:---|
| 🧱 | **Modular Design**: Packages, services, and dotfiles are decoupled into core modules and environment profiles. |
| 🛡️ | **Validation & System-Health Engine**: One command (`arch-postinstall check/health/doctor`) to verify configuration conformance and runtime system health. |
| 🩺 | **Diagnostic Doctor**: Translates warnings and failures into root-cause comparisons with copy-paste remediation commands. |
| 🧩 | **Plugin-based Profiles**: Easily add new desktop environments (e.g., GNOME, KDE) by dropping a script into `profiles/`. |
| 🎨 | **Unified Theming**: 8 dual-mode curated theme schemes (16 presets) synchronized live across Hyprland, Waybar, SwayNC, Rofi, and terminals via `SUPER + Alt + T` (toggle) or `SUPER + Shift + T` (picker). |
| 👤 | **Profile-Based**: Supports `full`, `base`, or `dotfiles` installation modes. |
| 🔄 | **Idempotent & Safe**: All validation commands are strictly read-only; installation re-runs use safe flags. |
| 📜 | **Structured Logging & JSON**: Human-readable colorized reports alongside machine-readable JSON (`--json`). |
| 🔗 | **Symlinked Dotfiles**: Automated deployment with automatic backups of existing configs. |

<p align="right">(<a href="#table-of-contents">back to top</a>)</p>

---

## How it Works

The workbench implements a complete lifecycle from initial setup to verified production readiness:

```text
install ──> configure ──> validate (check) ──> health ──> diagnose (doctor) ──> optional fix
```

```mermaid
graph TD
    A[install.sh] --> B(core.sh)
    A --> S(system.sh)
    B --> C{Mode Selection}
    C -->|full| D[packages.sh]
    C -->|full| E[services.sh]
    C -->|full| F[users.sh]
    C -->|full| G[dotfiles.sh]
    C -->|full| P[profiles/*.sh]
    
    P --> D
    P --> E
    P --> G
    
    D --> I[(config/*.yaml)]
    G --> I

    V[bin/arch-postinstall] -->|check / health / doctor| I
    V -->|inspects runtime| RT(System / Services / Kernel / Storage)
```

<p align="right">(<a href="#table-of-contents">back to top</a>)</p>

---

## Validation & System Health

The repository includes a post-installation validation, health, and diagnostics framework via `bin/arch-postinstall` or `make`.

### Commands

```bash
# 1. Configuration Conformance: Verify installed system matches config/base.yaml and profile YAML
./bin/arch-postinstall check

# 2. Runtime System Health: Check active daemons, failed units, storage, RAM, and network
./bin/arch-postinstall health

# 3. Diagnostic Doctor: Root-cause diagnosis with copy-paste fix commands
./bin/arch-postinstall doctor

# 4. Apply suggested remediations interactively (or pass -y to auto-confirm)
./bin/arch-postinstall fix
./bin/arch-postinstall doctor --fix -y

# 5. Status Dashboard: Complete configuration + runtime health scorecard
./bin/arch-postinstall status

# 6. Dry-run Execution Plan: Preview desired vs current state without modifying the system
./bin/arch-postinstall plan --profile hyprland

# 7. Package Drift: Detect explicitly installed packages missing from YAML configs
./bin/arch-postinstall drift --export

# 8. List check categories or output pure JSON for automation
./bin/arch-postinstall list categories
./bin/arch-postinstall status --json
```

Common flags: `--fix`, `-y/--yes`, `-j/--json`, `--export`, `-d/--dry-run`, `--skip-update`, `--skip-checklist`, `-v/--verbose`, `-q/--quiet`, `-n/--no-color`, `-p/--profile NAME`, `-c/--config PATH`, `-V/--version`, `-h/--help`.

### Validation Categories

| Category | Scope | Key Probes |
|---|---|---|
| `base` | Core OS & Hardware ID | Arch Linux release, hostname, timezone, locale, CPU microcode, kernel |
| `boot` | Bootloader & ESP | UEFI/BIOS mode, ESP mount, systemd-boot/GRUB/Limine/rEFInd, vmlinuz/initramfs sync |
| `packages` | Package Conformance | Pacman DB lock, YAML package conformance, AUR packages, orphan packages, updates |
| `systemd` | System Daemons | System running state, failed units, declarative services, user audio units |
| `filesystem` | Storage & Mounts | Root `/`, `/boot`, `/home`, capacity % thresholds, inode limits, ro mounts, SMART |
| `network` | Networking | Interfaces, IPs, default route, DNS resolution, HTTP/ICMP reachability, net daemons |
| `time` | Time Sync | Timezone match, clock synchronization, NTP status, timesyncd/chrony |
| `security` | Access & Posture | Unprivileged user, wheel group, UID 0 accounts, SSH permissions, firewall status |
| `hardware` | System Resources | CPU topology, RAM/swap pressure, GPU controllers, PCIe/USB devices |
| `desktop` | Graphical Environment | Hyprland Lua configuration, Wayland session, XDG portals, desktop tools |
| `audio` | Sound Subsystem | PipeWire stack, wireplumber, user services, audio sinks |
| `bluetooth` | Wireless Controllers | Bluetooth hardware detection, bluez daemon, rfkill block status (clean skip if unconfigured) |
| `power` | Chassis & Power | Laptop detection, battery health, power profiles daemon, CPU thermal zones |
| `maintenance`| Housekeeping | Pending package updates, orphan hygiene, journal disk footprint, trim timers |

### Exit Codes

| Code | Status | Meaning |
|---|---|---|
| `0` | `PASS` | All checks passed or skipped |
| `1` | `WARN` | System has non-critical warnings |
| `2` | `FAIL` | One or more check failures detected |
| `3` | `USAGE`| Invalid CLI options or argument syntax |
| `4` | `DEP`  | Missing critical dependency |

<p align="right">(<a href="#table-of-contents">back to top</a>)</p>

---

## Requirements

- Arch Linux (fresh installation)
- Non-root user with `sudo` privileges
- Active internet connection
- GNU `bash` 5.0+

Required packages:

| Package | Why |
|---|---|
| `git` | Cloning the repository |
| `curl` | Downloading installer/bootstrap scripts |
| `yq` | **Hard dependency** — all configuration is read through it (`kislyuk/yq`, Arch `extra/yq`) |
| `jq` | Powers `kislyuk/yq`, `tests/test_json.sh`, and Waybar scripts (`--json` itself is pure bash) |

```bash
sudo pacman -S --needed git curl yq jq
```

> **Note:** `yq` is not optional. The `full` and `base` flows install it automatically during
> `apply_system_updates`, before any configuration is read. The `dotfiles` flow and the
> standalone module/`make` targets do **not**, so it must already be present — otherwise the tool
> aborts rather than proceeding on an empty configuration. If you see
> `Required dependency 'yq' not found`, install it with the command above.

Optional developer / lint tools (for `make lint` and local CI parity):

| Package | Why |
|---|---|
| `shellcheck` | Static analysis (`shellcheck -S warning`; AUR alternative: `shellcheck-bin`) |
| `python` | Runs `tests/lint_docs.sh` (Markdown links, fences, manual widths) |
| `lua` | Syntax-checks `dotfiles/hypr/**/*.lua` via `luac -p` |
| `fish` | Syntax-checks Fish scripts via `fish -n` |
| `rofi`, `kitty` | Optional local validators (`rofi -dump-theme`, `kitty +runpy`) |

```bash
sudo pacman -S --needed shellcheck python lua fish
# Or prebuilt ShellCheck binary (no Haskell deps):
# yay -S --needed shellcheck-bin
```

Run `make prereq` to check required and optional dependencies on your machine.

<p align="right">(<a href="#table-of-contents">back to top</a>)</p>

---

## Quick Start

```bash
git clone https://github.com/CozyRunner/arch-post-install.git
cd arch-post-install
chmod +x install.sh bin/arch-postinstall
./install.sh
```

<p align="right">(<a href="#table-of-contents">back to top</a>)</p>

---

## Usage

### Interactive & CLI Mode

```bash
./install.sh                    # Interactive setup with pre-flight checklist
./install.sh full -d            # Safe rootless dry-run preview (delegates to plan)
./install.sh full -y            # Non-interactive full install
./install.sh --skip-update      # Skip pacman -Syu during install
./install.sh --skip-checklist   # Skip interactive pre-flight checklist
./install.sh -p hyprland -v     # Target profile with verbose logging
./install.sh -h                 # Show all installer flags
```

### Modes

| Mode | Description |
|------|-------------|
| `full` | Base + Hyprland + dotfiles (default) |
| `base` | System essentials only (no DE) |
| `dotfiles` | Deploy configurations only |

### Makefile Shortcuts

```bash
make install                # Interactive installer
make checklist              # Run pre-flight checklist before install (MODE=, PROFILE=)
make full                   # Full install (base + Hyprland + dotfiles)
make base                   # Base packages only
make dotfiles               # Deploy dotfiles
make packages               # Install Hyprland packages only
make fonts                  # Install fonts
make fish                   # Setup Fish + Fisher
make flatpak                # Install Flatpak and Flathub apps
make check                  # Run post-installation configuration validation
make health                 # Run runtime system-health checks
make doctor                 # Run automated diagnostics & remediation suggestions
make fix                    # Interactively apply diagnostic remediation commands
make status                 # Run full system status scorecard
make plan                   # Preview dry-run execution plan
make drift                  # Detect packages missing from YAML configs
make clean-backups          # Prune old ~/.config-backup-* directories (keep newest 3)
make restore                # Restore ~/.config from newest ~/.config-backup-*
make prereq                 # Check required and optional dependencies
make zram                   # Configure ZRAM compressed swap
make btrfs                  # Configure Btrfs Snapper snapshots & snap-pac
make firewall               # Configure UFW firewall
make test                   # Execute full automated test suite
make test-fast              # Run fast unit/CLI test suites
make lint                   # Run slot linter, syntax, YAML, JSON, Lua, Fish, Rofi & Kitty checks
make clean                  # Clear logs/
make help                   # Show all targets and flags
```

Makefile flags: `V=1` (verbose), `JSON=1` (JSON output), `DRY=1` (dry-run), `PROFILE=`, `CONFIG=`, `MODE=`.

<p align="right">(<a href="#table-of-contents">back to top</a>)</p>

---

## File Structure

```text
arch-post-install/
├── .github/workflows/lint.yml # CI test + shellcheck gate
├── assets/                    # Repository light/dark banner images
├── bin/
│   └── arch-postinstall       # Unified CLI entry point (check, health, doctor, fix, status, plan, drift, install, list)
├── lib/
│   ├── common.sh              # Shared utilities, privilege checks, JSON escaping
│   ├── yaml.sh                # Shared yq YAML parser sourced by both engines
│   ├── drift.sh               # Explicit native/AUR package drift detector
│   ├── output.sh              # Formatting, ANSI detection, category headers, scorecards
│   ├── checks.sh              # Assertions API, check registry, pure-bash JSON serializer
│   ├── doctor.sh              # Automated diagnosis & fix generator
│   └── planner.sh             # Dry-run execution planner (desired vs current state)
├── scripts/
│   ├── check/                 # 14 validation & health check modules
│   │   ├── base.sh            # OS, hostname, timezone, locale, microcode, kernel
│   │   ├── boot.sh            # UEFI/BIOS mode, ESP partition, bootloader, initramfs sync
│   │   ├── packages.sh        # Pacman DB, YAML package conformance, orphans, updates
│   │   ├── systemd.sh         # System state, failed units, declarative services, user units
│   │   ├── filesystem.sh      # Mountpoints, disk capacity, inode, ro checks, SMART
│   │   ├── network.sh         # Interfaces, IP assignment, default gateway, DNS, connectivity
│   │   ├── time.sh            # Clock sync, timezone conformance, NTP daemons
│   │   ├── security.sh        # User accounts, wheel group, UID 0 accounts, SSH, firewall
│   │   ├── hardware.sh        # CPU topology, RAM & swap utilization, GPU controllers
│   │   ├── desktop.sh         # Hyprland config, Wayland session, portals, dotfiles
│   │   ├── audio.sh           # PipeWire stack, wireplumber, user audio units, sound sinks
│   │   ├── bluetooth.sh       # Controller detection, bluez daemon, rfkill block state
│   │   ├── power.sh           # Chassis detection, battery health, power profiles, thermals
│   │   └── maintenance.sh     # Updates, orphan hygiene, journal size, timers, mirrors
│   ├── checklist.sh           # Pre-flight installation readiness checker
│   ├── install_yay.sh         # AUR helper setup
│   ├── setup_fish.sh          # Fish + Fisher + plugins
│   ├── setup_kwallet.sh       # PAM configuration for KWallet auto-unlock
│   ├── setup_waybar_media.sh  # Waybar media player integration
│   └── fonts.sh               # Font installation
├── config/
│   ├── base.yaml              # Core packages & system settings
│   ├── hyprland.yaml          # Hyprland packages, services & dotfiles
│   ├── user.yaml              # User keybinding overrides & theme preferences
│   └── checks.conf            # Check thresholds, timeouts, and override rules
├── docs/
│   ├── archive/               # Legacy pre-Lua Hyprland .conf snapshots (read-only)
│   ├── check-framework.md     # Developer guide for writing check modules
│   ├── KNOWLEDGE_BASE.md      # Technical architecture & protocol reference
│   └── roadmap.md             # Development phases and roadmap
├── tests/
│   ├── test_runner.sh         # Master automated test harness (6 suites)
│   ├── test_framework.sh      # Framework and assertion unit tests
│   ├── test_cli.sh            # CLI interface and exit code tests
│   ├── test_json.sh           # JSON schema and ANSI compliance tests
│   ├── test_categories.sh     # Mocked assertion category tests
│   ├── test_plan.sh           # Planner state & dry-run tests
│   ├── test_regressions.sh    # Fast regression safety test suite
│   └── lint_check_slots.sh    # Static linter for warn/fail remediation slots
├── modules/
│   ├── core.sh                # Engine: logging, run_logged, sudo keepalive, yq wrapper
│   ├── system.sh              # System-wide setup (pacman tuning, ZRAM, firewall, shell)
│   ├── btrfs.sh               # Automated Btrfs snapshot management with Snapper & snap-pac
│   ├── packages.sh            # Pacman & AUR package installation
│   ├── services.sh            # Systemd service management
│   ├── users.sh               # User configuration & locale
│   ├── flatpak.sh             # Flatpak runtime & app management
│   └── dotfiles.sh            # Symlink deployment with backup
├── profiles/
│   └── hyprland.sh            # Hyprland environment orchestrator (plugin)
├── dotfiles/                  # 19 config dirs (16 symlinked by config/hyprland.yaml)
├── AGENTS.md                  # Guidelines for AI coding agents
├── ARCHITECTURE.md            # Technical architecture documentation
├── CHANGELOG.md               # Release and change history
├── CODE_OF_CONDUCT.md         # Contributor Covenant v2.1
├── CONTRIBUTING.md            # Contribution workflow & standards
├── IMPROVEMENTS.md            # Defect backlog and verification log
├── LICENSE                    # MIT License (dotfiles/nvim/ is Apache-2.0)
├── SECURITY.md                # Security policy and reporting
├── install.sh                 # Installation entry point
├── Makefile                   # Development shortcuts & automation
└── logs/                      # Timestamped installation logs
```

<p align="right">(<a href="#table-of-contents">back to top</a>)</p>

---

## Theming System

The unified theme engine provides a cohesive, eye-pleasing aesthetic across 8 curated dual-mode theme families (16 presets):

- 🌑 **Dark Mode**: High-contrast, easy-on-the-eyes dark palettes
- ☀️ **Light Mode**: Crisp, clean light variants

### Theme Schemes

| Theme Scheme | Dark Variant | Light Variant | Vibe & Aesthetics |
|--------------|--------------|---------------|-------------------|
| **Catppuccin** | Catppuccin Mocha | Catppuccin Latte | Soothing pastel palette with high contrast and cozy aesthetic. |
| **Tokyo Night** | Tokyo Night Storm / Night | Tokyo Night Day | High-contrast neon blues, purples, and crisp whites. Modern synthwave aesthetic. |
| **Gruvbox** | Gruvbox Dark | Gruvbox Light | Retro, warm, earthy tones with distinctive yellows and oranges. Easy on the eyes. |
| **Everforest** | Everforest Dark | Everforest Light | Natural, muted greens and soft earthy background tones. Clean and organic. |
| **Nord** | Nord Dark | Nord Light / Snow | Cool, arctic ice blues and slate grays. Minimalist and clean. |
| **Rosé Pine** | Rosé Pine | Rosé Pine Dawn | Pastel, dreamy, soft pink and lavender tones. |
| **Glassmorphism** | Lumina Dark | Lumina Light | Frosted electric glass aesthetic with deep navy / white base and vivid indigo/cyan accents. |
| **Default Dark/Light** | Dark Theme | Light Theme | Standard high-contrast dark and light system themes. |

Toggle dark/light mode instantly with **`SUPER + Alt + T`**, or open the interactive Theme Scheme Picker with **`SUPER + Shift + T`**. The system synchronizes the following components in real time:

1. **Hyprland** — Border gradients, opacity, shadow colors, and layer rules via `~/.cache/arch-theme/theme.lua`.
2. **Waybar** — Standalone `~/.cache/arch-theme/waybar-style.css` (plus `style-minimal.css` when in Minimal Mode).
3. **SwayNC** — Standalone `~/.cache/arch-theme/swaync-style.css` for notifications and quick-action panel.
4. **Kitty / Alacritty** — Terminal color schemes (`kitty-theme.conf` / `alacritty-theme.toml`).
5. **Rofi** — Dynamic RASI palette (`rofi-colors.rasi`) for launchers and menus.
6. **Hyprlock** — Lock screen color palette (`hyprlock-colors.conf`).
7. **Oh My Posh & Fish** — Prompt theme (`ohmyposh.omp.json`) and Fish syntax palette (`fish-theme.fish`).
8. **GTK3 & Icons** — `adw-gtk3` / `adw-gtk3-dark` preference and scheme-matched icon theme via `gsettings`.
9. **Wallpapers** — Coordinated dark/light wallpapers via `wonderwall.sh` and `hyprpaper` v0.8+.

See [Theming & Wallpapers](dotfiles/hypr/manuals/theming-wallpapers.md) for full details.

<p align="right">(<a href="#table-of-contents">back to top</a>)</p>

---

## Keybindings

### Core & Applications
| Keybinding | Action |
|------------|--------|
| `SUPER + Q` | Launch primary terminal (Kitty) |
| `SUPER + Return` | Launch secondary terminal (Alacritty) |
| `SUPER + Space` / `SUPER + R` | Application Launcher (Recent Apps default & All Apps view) |
| `SUPER + E` | File Manager (Nautilus) |
| `SUPER + B` | Web Browser (Chromium) |
| `SUPER + I` / `SUPER + D` | Quick Settings Floating Menu (Control Center) |
| `SUPER + N` / `SUPER + Shift + N` | Toggle Notification Center (SwayNC) |
| `SUPER + V` | Clipboard History Manager |
| `CTRL + SHIFT + Escape` | Task Manager (btop) |

### Window Management & Layout
| Keybinding | Action |
|------------|--------|
| `SUPER + C` / `ALT + F4` / `CTRL + SUPER + F4` | Close Active Window |
| `SUPER + Shift + C` | Force-Kill Active Window |
| `CTRL + ALT + Delete` | Close All Open Windows |
| `SUPER + Shift + V` | Toggle Window Floating |
| `SUPER + F` | Toggle True Fullscreen |
| `SUPER + ALT + F` | Toggle Maximized Window |
| `SUPER + ALT + Up` / `Down` | Maximize / Restore Window |
| `SUPER + T` | Pin Active Window |
| `SUPER + BackSpace` | Center Floating Window |
| `SUPER + P` | Pseudo Tile Layout |
| `SUPER + J` | Toggle Dwindle Split |
| `SUPER + Arrow Keys` | Move Focus (Left / Right / Up / Down) |
| `SUPER + Shift + Arrow Keys` | Move Active Window (Left / Right / Up / Down) |
| `ALT + Tab` / `ALT + Shift + Tab` | Cycle Windows Forward / Backward |
| `SUPER + Tab` | Cycle Windows & Bring to Top |
| `SUPER + LMB (Drag)` | Drag & Move Window |
| `SUPER + RMB (Drag)` | Resize Window |

### Workspaces & Desktops
| Keybinding | Action |
|------------|--------|
| `SUPER + [1-9, 0]` | Switch to Workspace 1–10 |
| `SUPER + Shift + [1-9, 0]` | Move Active Window to Workspace 1–10 |
| `CTRL + SUPER + Left / Right` | Cycle Previous / Next Workspace |
| `CTRL + SUPER + D` | Switch to Empty Workspace |
| `SUPER + S` | Toggle Special Workspace (Scratchpad) |
| `SUPER + SHIFT + X` | Move Window to Special Workspace |
| `SUPER + Scroll Up / Down` | Switch Workspace via Mouse Wheel |

### System, Utilities, Capture & Media
| Keybinding | Action |
|------------|--------|
| `SUPER + Alt + T` | Toggle Dark / Light Mode |
| `SUPER + Shift + T` | Open Theme Scheme Picker |
| `SUPER + Shift + W` | Local Wallpaper Picker |
| `SUPER + Alt + W` | WonderWall 4K Wallpaper Browser |
| `SUPER + L` | Lock Screen (hyprlock) |
| `SUPER + Escape` | Power Management Menu |
| `SUPER + Shift + Q` | Logout Session (`session.sh logout`) |
| `SUPER + Shift + P` | Simple Package Manager ([SPM](https://github.com/adelmonte/Simple_Package_Manager) TUI) |
| `SUPER + Alt + P` | TUI Applications Launcher Menu |
| `SUPER + K` | Keybindings Guide rendered with [Glow](https://github.com/charmbracelet/glow) (`manuals.sh`) |
| `SUPER + Alt + M` | Interactive User Manuals Menu (Keybindings, Desktop, Theming, CLI) |
| `SUPER + Alt + A` | Keep Awake Duration Menu (Temporarily Prevent System Sleep) |
| `SUPER + Alt + C` | Calendar & Tasks (Calcure TUI) |
| `SUPER + Shift + J` | Daily Journal & Notes (tui-journal) |
| `SUPER + Shift + G` | GTK Configuration Tool (nwg-look) |
| `SUPER + F1` / `SUPER + F2` | Display Brightness `-5%` / `+5%` |
| `SUPER + F5` | Firmware Update Check |
| `Print` / `SUPER + Shift + S` | Snipping Tool Screenshot (Area & Clipboard) |
| `ALT + Print` | Screenshot Active Window |
| `SHIFT + Print` | Screenshot Current Monitor |
| `CTRL + Print` | Screenshot All Monitors |
| `SUPER + Print` | Interactive Screenshot Menu |
| `SUPER + Shift + O` | Extract Text from Selected Region (OCR Area → Clipboard) |
| `SUPER + Ctrl + O` | Extract Text from Full Screen (OCR Screen → Clipboard) |
| `SUPER + Alt + O` | Extract Text from Active Window (OCR Window → Clipboard) |
| `SUPER + Alt + Print` | Interactive Text Extraction (OCR) Menu |
| `SUPER + Shift + R` | Record Selected Region (`gpu-screen-recorder`) |
| `SUPER + Ctrl + R` | Record Entire Screen |
| `SUPER + Alt + Shift + R` | Record Active Display |
| `SUPER + Alt + S` | Stop Active Screen Recording |
| `SUPER + Alt + R` | Interactive Screen Recording Menu |
| `XF86AudioRaise / Lower` | Volume Control (wpctl) |
| `XF86AudioMute / MicMute` | Mute Output / Microphone |
| `XF86AudioPlay / Pause / Next / Prev` | Media Playback Control (`playerctl`) |
| `XF86MonBrightnessUp / Down` | Display Brightness (brightnessctl) |

<p align="right">(<a href="#table-of-contents">back to top</a>)</p>

---

## Included Stack

| Category | Components |
|:---:|:---|
| **Compositor** | [Hyprland](https://hyprland.org) (Native Lua Engine), [hyprpaper](https://github.com/hyprwm/hyprpaper), [hypridle](https://github.com/hyprwm/hypridle), [hyprlock](https://github.com/hyprwm/hyprlock) |
| **Bar/UI** | [Waybar](https://github.com/Alexays/Waybar), [SwayNotificationCenter (SwayNC)](https://github.com/ErikReider/SwayNotificationCenter) / [Dunst](https://dunst-project.org/) (optional fallback) |
| **Launcher** | [Rofi](https://github.com/davatorium/rofi) (Custom Floating & Dmenu Themes) |
| **Terminal** | [Kitty](https://sw.kovidgoyal.net/kitty/), [Alacritty](https://alacritty.org/) |
| **File Manager** | [Nautilus](https://apps.gnome.org/Nautilus/), [Superfile](https://github.com/yorukot/superfile), [Yazi](https://github.com/sxyazi/yazi) |
| **Editor** | [Neovim](https://neovim.io) ([LazyVim](https://lazyvim.github.io) setup) |
| **Package Manager** | [SPM](https://github.com/adelmonte/Simple_Package_Manager) (Simple Package Manager TUI), [yay](https://github.com/Jguer/yay) (AUR helper) |
| **Productivity & TUI** | [Glow](https://github.com/charmbracelet/glow) (CLI & TUI Markdown Reader for offline manuals), [Calcure](https://github.com/anufrievroman/calcure) (Calendar & Tasks TUI), [TUI-Journal](https://github.com/AmmarAbouZor/tui-journal) (Terminal Journal & Notes TUI), [Posting](https://github.com/darrenburns/posting) (REST/API Client), [btop](https://github.com/aristocratos/btop), [ncdu](https://dev.yorhel.nl/ncdu) |
| **Multiplexer** | [Zellij](https://zellij.dev/) |
| **Browser** | [Chromium](https://www.chromium.org/) |
| **Media** | [MPV](https://mpv.io/), [imv](https://github.com/epezent/imv), [feh](https://feh.finalrewind.org/), [Evince](https://wiki.gnome.org/Apps/Evince) |
| **Screenshot & OCR** | [grim](https://gitlab.freedesktop.org/emersion/grim), [slurp](https://github.com/emersion/slurp), [Tesseract OCR](https://github.com/tesseract-ocr/tesseract), [wl-clipboard](https://github.com/bugaevc/wl-clipboard), [GPU Screen Recorder](https://git.dec05eba.com/gpu-screen-recorder/about/) |
| **Audio** | [PipeWire](https://pipewire.org/), [WirePlumber](https://pipewire.pages.freedesktop.org/wireplumber/) |
| **Network** | [NetworkManager](https://wiki.archlinux.org/title/NetworkManager) |
| **Security** | [KWallet](https://utils.kde.org/projects/kwalletmanager/), `pam_kwallet5` |
| **Power & Session** | [systemd-inhibit](https://www.freedesktop.org/software/systemd/man/systemd-inhibit.html) (Keep Awake temporary sleep inhibitor), [hyprlock](https://github.com/hyprwm/hyprlock) |
| **Theming** | [nwg-look](https://github.com/nwg-piotr/nwg-look) (GTK Configuration Tool), [Papirus Icons](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme), [Adwaita](https://gnome.pages.gitlab.gnome.org/libadwaita/doc/), [Kvantum](https://github.com/tsujan/Kvantum) |

<p align="right">(<a href="#table-of-contents">back to top</a>)</p>

---

## Troubleshooting

### Sudo prompts during long installs

The installer automatically runs a background `sudo` keepalive loop (`start_sudo_keepalive` in `modules/core.sh`). Avoid granting unrestricted `NOPASSWD: ALL` in `/etc/sudoers`; if needed, prefer extending `timestamp_timeout` via `visudo`:
```text
Defaults timestamp_timeout=30
```

### `Required dependency 'yq' not found` (exit code 4)

Install Arch's `yq` package (`kislyuk/yq`, the `jq`-based YAML wrapper):
```bash
sudo pacman -S --needed yq
```

### Stale pacman lock (`/var/lib/pacman/db.lck`)

Verify no `pacman`/`yay` process is running before removing the stale lock:
```bash
pgrep -a 'pacman|yay' || sudo rm /var/lib/pacman/db.lck
```

### `doctor --fix` refuses a remediation

`fix_cmd_is_safe` (`lib/checks.sh`) blocks shell metacharacters, `$` substitutions, and binaries outside `FIX_CMD_ALLOWED_CMDS`. Run the command manually after inspecting it, or update the allowlist in `lib/checks.sh` if it should be permitted.

### Theme colors missing on cold cache

Regenerate out-of-tree theme artifacts under `~/.cache/arch-theme/`:
```bash
~/.config/hypr/scripts/sync_theme.sh --all
```

### Fonts look broken

```bash
make fonts
```

### Theme toggle not working

Ensure the toggle script is executable:
```bash
chmod +x ~/.config/hypr/scripts/toggle_theme.sh
```

### AUR packages fail to build

Install required build tools:
```bash
sudo pacman -S --needed base-devel
```

### Hyprland doesn't start

Check logs:
```bash
hyprctl rollinglog
# Or check the session log directly:
cat "$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/hyprland.log"
```

### Sound not working

Restart PipeWire user services:
```bash
systemctl --user restart pipewire pipewire-pulse wireplumber
```

<p align="right">(<a href="#table-of-contents">back to top</a>)</p>

---

## Customization

### Add custom packages

Edit `config/base.yaml` or `config/hyprland.yaml`. The workbench automatically skips already installed packages.

```yaml
packages:
  pacman:
    - firefox
    - vlc
  aur:
    - visual-studio-code-bin
    - spotify
```

### Add dotfiles

Place your configuration directory in `dotfiles/` and add it to `config/hyprland.yaml`. Existing directories in `~/.config/` will be safely backed up to `~/.config-backup-<timestamp>/` before symlinks are created.

```yaml
dotfiles:
  - my-cool-app-config
```

### Change default theme

The theme system tracks state in `~/.cache/theme_scheme` (`glassmorphism`, `catppuccin`, `tokyonight`, `gruvbox`, `everforest`, `nord`, `rose-pine`, `default`) and `~/.cache/theme_mode` (`dark` or `light`).

Switch schemes interactively using the Theme Picker (`SUPER + Shift + T` or `~/.config/hypr/scripts/theme_picker.sh`), toggle light/dark (`SUPER + Alt + T` or `~/.config/hypr/scripts/toggle_theme.sh`), or set an explicit mode and scheme via:
```bash
~/.config/hypr/scripts/toggle_theme.sh dark catppuccin
```

### Advanced: Custom Profiles

The workbench supports a modular architecture for desktop environments. To add a new profile (e.g., `gnome`):

1. Create `config/gnome.yaml` with required packages and dotfiles.
2. Create `profiles/gnome.sh` and define a `setup_gnome()` function (all scripts in `profiles/*.sh` are automatically sourced by `install.sh`).
3. Call `setup_gnome` within the appropriate mode handler in `install.sh`.

<p align="right">(<a href="#table-of-contents">back to top</a>)</p>

---

## Contributing

Contributions are welcome! Please read our [CONTRIBUTING.md](CONTRIBUTING.md) and [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) for details on our code of conduct and the process for submitting pull requests.

<p align="right">(<a href="#table-of-contents">back to top</a>)</p>

---

## License

MIT License — see [LICENSE](LICENSE) for details.

> **Third-party notice:** [dotfiles/nvim/](dotfiles/nvim/) originates from the LazyVim starter template and carries its own Apache License 2.0 ([dotfiles/nvim/LICENSE](dotfiles/nvim/LICENSE)). Bundled wallpapers and icon themes remain subject to their respective upstream licenses.

<p align="right">(<a href="#table-of-contents">back to top</a>)</p>

---

## Credits

- [Hyprland](https://hyprland.org) - Dynamic tiling compositor
- [Catppuccin](https://github.com/catppuccin/catppuccin) - Color palettes
- [LazyVim](https://lazyvim.github.io) - Neovim configuration
- All open-source contributors

<p align="right">(<a href="#table-of-contents">back to top</a>)</p>

# System Architecture & Technical Design Guide

This document provides a comprehensive technical deep-dive into the architectural design, execution lifecycle, configuration engine, and desktop subsystem of the **Arch Linux Post-Installation Workbench**.

---

## 1. High-Level Architecture Overview

The system is split into three primary subsystems:
1. **The Post-Installation Workbench**: A declarative, idempotent shell engine that provisions packages, system daemons, user permissions, and symlinks dotfiles.
2. **The Post-Installation Validation & Health Framework**: A read-only verification engine that checks configuration conformance against declared state, assesses live runtime health, and provides actionable remediation diagnostics (`arch-postinstall`).
3. **The Modern Desktop Runtime**: A production-ready Wayland environment powered by **Hyprland (Lua Engine)**, Waybar, Rofi, and a centralized multi-scheme theming engine.

```mermaid
graph TD
    subgraph Workbench ["1. Post-Installation Engine"]
        A[install.sh] --> B(modules/core.sh)
        B --> C{Execution Mode}
        C -->|Packages| D[modules/packages.sh]
        C -->|Services| E[modules/services.sh]
        C -->|Users| F[modules/users.sh]
        C -->|Dotfiles| G[modules/dotfiles.sh]
        C -->|Profiles| H[profiles/hyprland.sh]
        
        D --> I[(config/*.yaml)]
        G --> I
    end

    subgraph Validation ["2. Validation & Health Engine"]
        V[bin/arch-postinstall] --> LC(lib/common.sh)
        V --> LY(lib/yaml.sh)
        V --> LK(lib/checks.sh)
        V --> LD(lib/doctor.sh)
        V --> LR(lib/drift.sh)
        V --> LO(lib/output.sh)
        V --> LP(lib/planner.sh)
        
        LK --> SC[scripts/check/*.sh]
        SC -->|Reads Source of Truth| I
        SC -->|Inspects Live System| RT(systemd / kernel / pacman / mounts)
        
        V -->|check| V1[Declarative Conformance]
        V -->|health| V2[Runtime System Health]
        V -->|doctor / fix| V3[Diagnostics & Safe Fixes]
        V -->|plan| V4[Execution Plan Preview]
        V -->|drift| V5[Package Drift Detection]
    end

    subgraph Runtime ["3. Desktop Runtime Subsystem"]
        J[~/.config/hypr/hyprland.lua] --> K[config/monitors.lua]
        J --> L[config/looknfeel.lua]
        J --> M[config/input.lua]
        J --> N[config/rules.lua]
        J --> O[config/keybinds/init.lua]
        J --> P["~/.cache/arch-theme/theme.lua"]
        
        Q[scripts/toggle_theme.sh] -->|invokes| ST[scripts/sync_theme.sh --all]
        ST -->|writes out-of-tree| P
        ST -->|writes out-of-tree| R[Waybar / SwayNC / Rofi / Kitty / Alacritty / Hyprlock / OMP / Fish]
    end

    G -.->|Symlinks to ~/.config| Runtime
```

---

## 2. Post-Installation Engine Design

### Design Principles
- **Declarative System State**: Configuration is declared in structured YAML files (`config/base.yaml`, `config/hyprland.yaml`), decoupling package lists and service definitions from shell logic.
- **Idempotency**: All module operations check current state (`pacman -Qi`, `systemctl is-enabled`, symlink validation) before executing changes, ensuring re-runs are safe and fast.
- **Fail-Safe Symlinking**: The dotfile deployment module automatically preserves timestamped backups of pre-existing user configurations before creating symlinks.
- **Structured Logging**: All operations output colorized console feedback while simultaneously logging detailed execution traces to `logs/install-<timestamp>.log` (`modules/core.sh`).

### Core Engine Modules (`modules/`)

| Module | Responsibility | Key Features |
|---|---|---|
| `core.sh` | Orchestration & engine utilities | YAML configuration engine (hard dependency on `yq`), logging handlers, network and root privilege validation. |
| `system.sh` | Core system provisioning & tuning | Pacman tuning (parallel downloads), reflector mirror tuning, ZRAM swap, UFW firewall, Bluetooth auto-enable, fonts, shell. |
| `btrfs.sh` | Disaster recovery & snapshots | Snapper subvolume snapshot configuration, automated pre/post pacman snapshots via `snap-pac`, retention timers. |
| `packages.sh` | Package lifecycle manager | Batch pacman and AUR installation via `yay`, missing dependency resolution, package presence verification. |
| `services.sh` | Systemd service manager | Parses and enables systemd `.service` and `.timer` units for both system and user bus. |
| `users.sh` | User accounts & permissions | Default shell assignment (Fish), supplementary group membership (`wheel`, `docker`; modern systemd/udev seat management obviates legacy audio/video groups), locale & timezone. |
| `flatpak.sh` | Flatpak & sandboxed apps | Flatpak runtime initialization, Flathub remote registration, and declarative Flatpak application deployment. |
| `dotfiles.sh` | Configuration deployment | Symlinks `dotfiles/*` into `$HOME/.config/` with automatic `~/.config-backup-<timestamp>/` preservation. |

---

## 3. Post-Installation Validation & Health Framework

The validation engine ensures that post-installation execution leaves the operating system in a 100% verified, production-ready state matching repository specifications without making destructive runtime changes.

```text
bin/arch-postinstall
├── lib/
│   ├── common.sh        # System introspection, UEFI/BIOS detection, JSON escaping
│   ├── yaml.sh          # Shared yq YAML parser helpers (used by both engines)
│   ├── output.sh        # TTY detection, colored icons (✓, ⚠, ✗, ○, ℹ), scorecards
│   ├── checks.sh        # Check accumulator, assertions engine, pure-bash JSON serializer
│   ├── doctor.sh        # Diagnosis engine: expected vs current diffs & copy-paste fixes
│   ├── drift.sh         # Declared vs explicitly installed package drift detector
│   └── planner.sh       # Dry-run execution planner (desired vs current state preview)
└── scripts/check/       # 14 Modular verification categories
    ├── base.sh          # OS, hostname, timezone, locale, microcode, kernel
    ├── boot.sh          # UEFI/BIOS mode, ESP partition, bootloader, initramfs sync
    ├── packages.sh      # Pacman DB lock, YAML package conformance, orphans, updates
    ├── systemd.sh       # System state, failed units, declarative services, user units
    ├── filesystem.sh    # Mountpoints, disk capacity %, inode %, read-only checks, SMART
    ├── network.sh       # Interfaces, IP assignment, default gateway, DNS, connectivity
    ├── time.sh          # Clock synchronization, timezone conformance, NTP daemons
    ├── security.sh      # User accounts, wheel group, UID 0 accounts, SSH posture, firewall
    ├── hardware.sh      # CPU topology, RAM & swap utilization, GPU controllers
    ├── desktop.sh       # Hyprland configuration, Wayland session, portals, dotfiles
    ├── audio.sh         # PipeWire stack, wireplumber, user audio units, sound sinks
    ├── bluetooth.sh     # Controller detection, bluez daemon, rfkill block state
    ├── power.sh         # Chassis detection, battery health, power profiles, thermals
    └── maintenance.sh   # Package updates, orphan hygiene, journal size, timers, mirrors
```

---

## 4. Desktop Runtime & Hyprland Lua Subsystem

Starting with Hyprland 0.55+, the compositor utilizes a native **Lua configuration engine** (`hyprland.lua`). The workbench structures this environment into an organized, modular hierarchy under `dotfiles/hypr/`:

```text
dotfiles/hypr/
├── hyprland.lua                  # Primary entry point (sources ~/.cache/arch-theme/theme.lua)
├── hypridle.conf                 # Idle lock, media pause & DPMS configuration
├── hyprlock.conf                 # Lock screen layout
├── hyprpaper.conf                # Wallpaper daemon base config
├── README.md                     # Hyprland index linking to manuals/
│
├── config/                       # Core compositor modules
│   ├── monitors.lua              # Displays, scaling & output resolutions
│   ├── programs.lua              # Application aliases
│   ├── env.lua                   # Global environment variables (Wayland, GTK, QT)
│   ├── autostart.lua             # Daemon launch hooks (hl.on('hyprland.start'))
│   ├── looknfeel.lua             # Gaps, borders, animations, blur, shadows
│   ├── input.lua                 # Keyboard layouts, touchpad, gestures
│   ├── rules.lua                 # Consolidated window & layer rules
│   ├── permissions.lua           # Hyprland security permission rules
│   │
│   └── keybinds/                 # Modular keybinding subsystem
│       ├── init.lua              # Keybind loader (+ optional user_overrides)
│       ├── core.lua              # Applications, window management, workspaces
│       ├── media.lua             # Volume, mic, brightness, media keys
│       ├── utilities.lua         # Power menu, screenshots, OCR, recording, Keep Awake
│       └── personal.lua          # Personal tool hotkeys, themes, wallpapers, manuals
│
├── themes/presets/               # 16 curated color palette presets (Lua)
├── manuals/                      # Offline user manuals rendered by glow
├── menus/                        # Structured Rofi menu JSON definitions
├── scripts/                      # Desktop automation scripts
└── assets/                       # Bundled wallpapers
```

### Lua Configuration Architecture & Lifecycle
1. **Module Resolution**: `hyprland.lua` augments Lua's `package.path` with `~/.config/hypr/` so submodules are loaded cleanly with standard `require("config.module_name")`.
2. **Event-Driven Autostart**: Rather than static `exec-once` directives, startup daemons are attached to the compositor lifecycle using `hl.on("hyprland.start", function() ... end)`.
3. **Dispatcher Mapping**: Keybindings map human-readable key chords to strongly typed dispatchers in the `hl.dsp.*` namespace (e.g. `hl.dsp.window.kill()`, `hl.dsp.window.float()`).

---

## 5. Unified Theming Engine

The theming system enables seamless dark/light switching and full palette transitions across 8 curated theme families (16 presets):

```mermaid
sequenceDiagram
    participant User
    participant Switcher as toggle_theme.sh / theme_picker.sh
    participant Sync as sync_theme.sh --all
    participant Cache as ~/.cache/arch-theme/
    participant Hypr as Hyprland / Hyprlock
    participant Bars as Waybar / SwayNC / Rofi
    participant Terms as Kitty / Alacritty / Fish / OMP
    participant Wall as wonderwall.sh (hyprpaper v0.8+)

    User->>Switcher: Trigger SUPER + Alt + T or SUPER + Shift + T
    Switcher->>Switcher: Write ~/.cache/theme_mode & theme_scheme
    Switcher->>Hypr: Set GTK3 theme & icon theme via gsettings
    Switcher->>Sync: Re-render all 9 theme targets
    Sync->>Cache: Generate theme.lua, waybar-style.css, swaync-style.css, rofi-colors.rasi, kitty-theme.conf, alacritty-theme.toml, hyprlock-colors.conf, ohmyposh.omp.json, fish-theme.fish
    Sync->>Bars: Reload Waybar (SIGUSR2 / waybar_mode.sh) & SwayNC (swaync-client -rs)
    Sync->>Terms: Reload Kitty (SIGUSR1, fallback SIGUSR2), Alacritty copy & Fish colors
    Switcher->>Wall: Apply matching wallpaper via hyprpaper IPC (no preload)
    Switcher-->>User: Desktop Notification (Scheme & Mode)
```

### Supported Theme Schemes
- **Catppuccin** (Mocha / Latte)
- **Tokyo Night** (Night / Day)
- **Gruvbox** (Dark / Light)
- **Everforest** (Dark / Light)
- **Nord** (Dark / Light Snow)
- **Rosé Pine** (Main / Dawn)
- **Glassmorphism** (Lumina Dark / Light)
- **Default Dark / Light**

---

## 6. Adding New Features

### Adding a New Package
1. For core system tools: Add package name to `config/base.yaml` under `packages.pacman` or `packages.aur`.
2. For desktop tools: Add package name to `config/hyprland.yaml`.

### Adding a New Dotfile Directory
1. Place your configuration folder under `dotfiles/<app_name>/`.
2. Register `<app_name>` under the `dotfiles` list in `config/hyprland.yaml`.

### Adding a New Keybinding
1. Navigate to `dotfiles/hypr/config/keybinds/`.
2. Add your binding using `hl.bind("MOD + KEY", hl.dsp.exec_cmd("command"))` in the appropriate module (`core.lua`, `utilities.lua`, or `personal.lua`).
3. Reload Hyprland with `hyprctl reload`.

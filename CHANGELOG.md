# Changelog

All notable changes to the **Arch Linux Post-Installation Workbench** are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Older entries use date-based headings prior to semantic release tagging; CLI version `2.2.0` is defined in `bin/arch-postinstall`.

## [Unreleased]

### Added
- `dotfiles/hypr/scripts/sync_theme.sh`, `dotfiles/ohmyposh/palettes.json`, `config/hyprland.yaml`, `tests/test_regressions.sh`:
  - Added **GTK3 & GTK4/Libadwaita theme synchronization** (`sync_gtk`, `resolve_gtk_theme`, `_set_ini_key`, `--component gtk`/`--gtk`/`--gtk-theme`), `default-dark` & `default-light` palettes in `palettes.json`, and `adw-gtk-theme` in `config/hyprland.yaml` so `~/.config/gtk-{3,4}.0/{gtk.css,settings.ini}` and `gsettings` stay aligned with the active scheme and mode.
- `dotfiles/waybar/config-minimal.jsonc`, `dotfiles/waybar/style-minimal.css`, `dotfiles/waybar/scripts/waybar_mode.sh`:
  - Added Waybar **Minimal Mode** (40px slim bar with Arch icon, workspaces, compact `HH:MM` clock, audio/network/battery icons, notification bell, and power button) alongside full **Pro Mode** (`config.jsonc`, 52px), persisted via `~/.cache/waybar_mode` with CLI/Rofi selector (`waybar_mode.sh [minimal|pro|toggle|menu|status|config-path|launch]`).
- `tests/test_regressions.sh`:
  - Added regression assertions covering Waybar Pro/Minimal configs, Arch icon right-click toggles, Appearance menu toggle, `autostart.lua` launch hook, `sync_theme.sh` minimal CSS & GTK3/GTK4 sync, SwayNC grouping/grid/`Mute Mic` toggle (`button.toggle:checked`), Waybar dynamic Bluetooth states & `border-glass`/`border-glow` token parity, and unique `active_border` gradients across all 16 Hyprland presets.
- `SECURITY.md`, `docs/archive/README.md`, `.github/PULL_REQUEST_TEMPLATE.md`, `.github/dependabot.yml`, `tests/lint_docs.sh`:
  - Added security reporting policy, legacy archive disclaimer, pull-request checklist template, weekly GitHub Actions Dependabot updates, and shared Markdown hygiene linter (`lint_docs.sh`).

### Changed
- `dotfiles/hypr/themes/presets/*.lua`, `dotfiles/hypr/theme.lua`:
  - Gave all 16 Hyprland theme presets (8 schemes × light/dark) distinct `active_border` color pairs, gradient angles (`0°`–`135°`), and `inactive_border` colors so no two themes share similar borders (removed `default`/`catppuccin` duplication).
- `dotfiles/waybar/{config.jsonc,config-minimal.jsonc,style.css}`, `dotfiles/swaync/{config.json,style.css,README.md}`:
  - Added dynamic Waybar Bluetooth state formats (`on`, `off`, `disabled`, `connected`, `connected-battery`, `no-controller`), tooltips, CSS state colors, and right-click power toggle (`bluetoothctl` + `rfkill unblock`).
  - Converted SwayNC mic button to a live-synced toggle (`󰍭 Mute Mic`) with POSIX `sh -c`, `update-command`, and `button.toggle:checked` / `button.active` red styling.
  - Removed inline internet speed meter from Waybar Pro Mode (`format-wifi`, `format-ethernet`) and moved `󰁞 {bandwidthUpBits:i}  󰁆 {bandwidthDownBits:i}` into hover tooltips for both Pro and Minimal modes.
- `dotfiles/hypr/scripts/toggle_theme.sh`, `dotfiles/hypr/manuals/theming-wallpapers.md`:
  - Wired `toggle_theme.sh` to `sync_theme.sh --gtk-theme` (replacing hardcoded `adw-gtk3`/`adw-gtk3-dark`) and documented out-of-tree `gtk-3.0.css` / `gtk-4.0.css` caching.
- `dotfiles/swaync/{config.json,style.css}`, `dotfiles/waybar/{config.jsonc,config-minimal.jsonc,style.css,colors-*.css,scripts/clipboard.sh}`, `dotfiles/hypr/config/{autostart,looknfeel}.lua`, `dotfiles/hypr/themes/presets/glassmorphism-{dark,light}.lua`, `Makefile`:
  - **Startup & layer rules:** Consolidated duplicate `sync_theme.sh --init` calls in `autostart.lua` into a single cold-start chain; added `ignore_alpha = 0.5` to SwayNC layer rules in `looknfeel.lua` and removed duplicates from `glassmorphism-{dark,light}.lua`.
  - **SwayNC UX & styling:** Enabled `notification-grouping` and `relative-timestamps`, increased `control-center-height` (`650` → `780`), replaced duplicate `OCR`/`Screenshot` buttons in `buttons-grid` with `Mute Mic` and `Bar Mode`, scoped CSS transitions, fixed button `min-width` overflow (`165px` → `140px`), and styled urgency (`.critical`/`.low`), actions, inline replies, groups, and MPRIS album art/buttons.
  - **Waybar performance, strict JSON & theme parity:** Converted `config.jsonc` to strict JSON (validated by `jq empty` in `make lint`), removed `"interface": "wl*"` in both configs for Wi-Fi + Ethernet support, replaced 1s `custom/language` polling with event-driven `hyprland/language`, stopped `clipboard.sh --tooltip` from calling `ensure_daemon()` and derived accent colors from `palettes.json`, raised clipboard interval (`3s` → `10s`), added middle-click updates/notification clear and right-click mute/lock, enabled `cpu`/`memory`/`temperature` tooltips & `btop` clicks, tightened drawer transitions (`500ms` → `220ms`), backfilled `border-glass`/`border-glow` across all dark palettes, and replaced hardcoded `rgba(...)` borders/glows in `style.css`.
- `.github/workflows/lint.yml`, `Makefile`:
  - Hardened CI with least-privilege `permissions: contents: read`, `concurrency` cancellation, `workflow_dispatch`, and `timeout-minutes`; replaced unpinned `ludeeus/action-shellcheck@master` with direct `shellcheck` via unified `make lint` (covering `dotfiles/rofi/theme-toggle.sh`, `dotfiles/yazi/preview.sh`, `bash -n`, `lint_check_slots.sh`, `lint_docs.sh`, `yq`, `jq`, `luac -p`, and `fish -n`); added `yq` compatibility check and dedicated Documentation Hygiene job.
  - Updated `Makefile` `lint` target so `shellcheck` fails on warnings when installed locally (instead of swallowing exit codes) and prints an install hint when absent.
- `dotfiles/waybar/config.jsonc`, `dotfiles/hypr/scripts/floating_menu.sh`, `dotfiles/hypr/scripts/sync_theme.sh`, `dotfiles/hypr/config/autostart.lua`, `dotfiles/waybar/README.md`, `dotfiles/hypr/manuals/user-manual.md`, `Makefile`:
  - Moved Waybar mode toggle to right-click on the Arch Linux icon (`custom/arch`) in both Waybar configs (removed from `clock`), added dynamic **Waybar Mode** toggle inside Control Center *Appearance & Theming*, updated `sync_waybar()` to preserve active mode config and append `style-minimal.css` across all 14 themes, switched autostart launch to `waybar_mode.sh launch`, validated `config-minimal.jsonc` in `make lint`, and updated documentation.
- Documentation quality overhaul across `README.md`, `ARCHITECTURE.md`, `AGENTS.md`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `IMPROVEMENTS.md`, `docs/KNOWLEDGE_BASE.md`, `docs/check-framework.md`, `docs/roadmap.md`, `dotfiles/{hypr,waybar,swaync,nvim}/README.md`, and `dotfiles/hypr/manuals/*`:
  - Aligned docs with `lib/yaml.sh`, `lib/drift.sh`, pure-bash `render_json()` schema, 48-entry `FIX_CMD_ALLOWED_CMDS`, out-of-tree `~/.cache/arch-theme/` caching, Lua-only Hyprland configs, Waybar Pro/Minimal modes, Contributor Covenant v2.1, ShellCheck/lint setup, `SC2337`, and `CONFIG_DIR` test isolation; trimmed `dotfiles/hypr/README.md` into an index linking to `manuals/`; tagged bare code fences and tightened `glow -w 100` manual tables.

### Fixed
- `Makefile`: Replaced bash-only `&>/dev/null` redirections with POSIX `>/dev/null 2>&1` across `prereq` and `lint` so Ubuntu `/bin/sh` (`dash`) does not execute optional missing validators like `rofi`.
- `lib/drift.sh`, `dotfiles/hypr/scripts/{clipboard,firmware_update,floating_menu,manuals,spm,sync_theme,tui_app}.sh`, `dotfiles/waybar/scripts/{clipboard,waybar_mode}.sh`, `tests/{test_cli,test_json,test_regressions}.sh`:
  - Resolved ShellCheck 0.11.0 warnings (`SC2034` unused `total`/`TERM_APP`, `SC2010`/`SC2155` Wayland socket lookup, `SC2154` `var_esc`) and 16 ShellCheck 0.12.0 `SC2337` warnings (replaced piped `grep -q` with `< <(cmd)` / `<<< "${var}"`).
- `lib/planner.sh`, `tests/test_plan.sh`, `tests/test_regressions.sh`:
  - Added `hostname` fallback and `tr < /etc/hostname` in `lib/planner.sh`, isolated `base.yaml` via `CONFIG_DIR` in `tests/test_plan.sh`, and mocked `pacman` in the Flatpak regression check for non-Arch CI runners.

## [2026-12-20]

### Added
- `dotfiles/hypr/hyprlock-colors-{scheme}-{mode}.conf`, `dotfiles/fish/themes/{scheme}-{mode}.fish`, `dotfiles/ohmyposh/palettes.json`:
  - Added full 7-scheme × 2-mode (`dark` and WCAG-AA `light`) palettes for Hyprlock, Fish, and Oh My Posh so lockscreen cards, shell syntax highlighting, and prompt pills match every desktop color scheme cleanly.
- `dotfiles/hypr/scripts/sync_theme.sh`:
  - Added `resolve_icon_theme` (`--icon-theme`) to select the best installed icon pack per scheme & light/dark mode (e.g., `Gruvbox-Plus-{Dark,Light}` for Gruvbox, falling back cleanly to `Papirus-{Dark,Light}` / `breeze` / `Adwaita`) and inject `configuration { icon-theme: ...; }` into `~/.cache/arch-theme/rofi-colors.rasi`.

### Changed
- `dotfiles/hypr/scripts/theme_picker.sh`, `dotfiles/rofi/theme-picker.rasi`:
  - Added theme-matched colored Nerd Font icons and bold titles adapted to light/dark contrast plus an `[active]` badge via Rofi `-markup-rows`, Pango-escaped `&`/`<`/`>` characters (fixing `Rosé Pine` failing Pango markup parsing and rendering as `DDD` in Rofi), updated selected row styling in `theme-picker.rasi` (`@bg-sel` + `@accent` border) so selected icons/titles remain legible, and changed placeholder `"buscar tema..."` to `"Search theme..."`.
- `dotfiles/hypr/scripts/toggle_theme.sh`, `profiles/hyprland.sh`, `dotfiles/rofi/{launchpad,modern}.rasi`, `Makefile`, `tests/test_regressions.sh`:
  - Wired `toggle_theme.sh` and `profiles/hyprland.sh` to `resolve_icon_theme`, replaced nonexistent `Slot-Beauty-Dark-Icons` in Rofi themes with `Papirus-Dark`, validated `palettes.json` in `make lint`, and added theme-matrix regression checks.

## [2026-12-19]

### Security
- `lib/checks.sh`, `scripts/check/security.sh`:
  - Hardened `fix_cmd_is_safe` to unwrap `sudo` / `xargs` wrappers and reject lone/trailing `&` even when `&&` appears earlier in the command; pruned risky generic tools (`rm`, `find`, `awk`, `passwd`, `visudo`) from `FIX_CMD_ALLOWED_CMDS`.
  - Fixed firewall remediation in `scripts/check/security.sh` to allow `OpenSSH` before applying `ufw default deny incoming` and pass `--needed --noconfirm` / `--force`.

### Fixed
- `lib/checks.sh`, `lib/doctor.sh`, `lib/drift.sh`, `lib/common.sh`, `tests/lint_check_slots.sh`:
  - Replaced newline-truncating `read -r` record parsing with zero-fork `unpack_check_record` so multi-line fields preserve `suggested_fix`, moved prose out of `assert_service_enabled`'s fix slot and included `lib/checks.sh` in `tests/lint_check_slots.sh`, fixed hyphenated group matching, sourced `output.sh` safely in `lib/drift.sh`, switched AUR drift checks from `-Qqm` to `-Qqem` + Flatpak drift, and fixed `get_chassis_type` `BAT*` fallback.
- `scripts/check/{audio,base,bluetooth,boot,desktop,filesystem,maintenance,network,packages,systemd}.sh`:
  - Fixed `findmnt -l -n -o TARGET,FSTYPE,OPTIONS` read-only mount detection (avoiding `errors=remount-ro` false positives) and `((smart_errors++))` `set -e` abort; fixed `journalctl --disk-usage` unit matching (`M`/`T`/`P`), case-insensitive `rfkill` Bluetooth detection, UKI `/boot` kernel checks & per-kernel initramfs warnings, `/etc/locale.conf` check & key-preserving remediation, broken-symlink validation in `desktop.sh`, `CUSTOM_CONFIG` forwarding across check modules, `network.sh` DNS fix masking, and `systemd.sh` `sudo` / user-unit checks.
- `dotfiles/hypr/scripts/{screenrecord,screenshot,ocr_extract,apply-gtk-settings,firmware_update,keep_awake,app_launcher}.sh`, `dotfiles/hypr/config/{autostart,keybinds/utilities,rules}.lua`, `scripts/setup_waybar_media.sh`:
  - Fixed 15-char `gpu-screen-reco` process matching, negative monitor coordinate parsing, OCR Pango markup escaping, `apply-gtk-settings.sh` empty-setting `pipefail` aborts, headless `SUPER + F5` firmware updates & `fwupdmgr` exit code `2`, `autostart.lua` cold-cache Waybar/SwayNC race, `keep_awake.sh` PID state cleanup race, `app_launcher.sh` user/Flatpak `.desktop` cache freshness and `$TERMINAL` tokenization, and `setup_waybar_media.sh` heredoc escaping, `mktemp`, JSONC commas, and backup globs.
- `dotfiles/alacritty/`, `dotfiles/waybar/`, `dotfiles/kitty/kitty.conf`, `dotfiles/fastfetch/about_pc.jsonc`, `dotfiles/hypr/`:
  - Wired Alacritty live theme sync via gitignored `runtime-theme.toml` and added `[colors.cursor]` / `[colors.selection]` to all 7 dark Alacritty presets; added missing `@accent-cyan`, `@bg-active`, `@bg-hover`, and `@foreground-dim` tokens to all dark Waybar CSS themes; changed hardcoded `"wlan0"` to `"wl*"`; removed `"output": "white"` in `about_pc.jsonc`; fixed 4 ignored keys in `kitty.conf`; escaped Waybar JSON in `kb_layout.sh` / `updates.sh` via `jq -nc`; aligned `light.lua` parity, pruned dead GTK3 paths in `toggle_theme.sh`, deduplicated `rules.lua`, and removed unused leftover Waybar/Hyprland files (`test_config.jsonc`, `backup/`, `workspaces.conf`).

## [2026-12-12]

### Fixed
- `scripts/setup_kwallet.sh`:
  - Conditionally sourced `modules/core.sh` when executed standalone so `log_step`/`log_debug`/`log_success` no longer fail with `command not found` under `set -euo pipefail`.
- `modules/btrfs.sh`:
  - Added missing `sudo` prefixes to `pacman`, `btrfs subvolume delete`, and `snapper -c root create-config /`, and switched timer enablement to `run_logged`.
- `install.sh`, `scripts/setup_fish.sh`, `modules/users.sh`:
  - Replaced interactive `chsh -s` with non-interactive `sudo chsh -s ... "$USER"`, switched Fisher downloads to `curl -fsSL`, and moved `setup_system_shell` in `full` mode after profile dotfiles deployment so `~/.config/fish` is linked before Fish setup runs.
- `profiles/hyprland.sh`, `dotfiles/hypr/config/keybinds/init.lua`:
  - Guarded headless/TTY `gsettings` and `xdg-user-dirs-update` calls against D-Bus-less exits, added early theme cache initialization (`sync_theme.sh --init` / `config/user.local.yaml`), and loaded `config.keybinds.user_overrides` via `pcall`.

### Changed
- `modules/core.sh`, `modules/packages.sh`, `modules/services.sh`, `modules/system.sh`, `modules/flatpak.sh`, `install.sh`, `bin/arch-postinstall`:
  - Upgraded `run_logged()` to stream real-time output via `PIPESTATUS[0]` instead of buffering in memory, added background `start_sudo_keepalive()` / `stop_sudo_keepalive()`, added `INSTALL_WARNINGS` aggregation and summary reporting, added per-package AUR fallback retry on batch `yay -S` failures, and added `--skip-update`, `--skip-checklist`, and fast `-p/--profile` validation.

## [2026-12-11]

### Fixed
- `dotfiles/hypr/scripts/{floating_menu,theme_picker,tui_app,manuals}.sh`:
  - Standardized all Rofi menu items and prompts onto crisp monochrome Nerd Font glyphs (`󰏘`, `󰒓`, `󰏗`, `󰆍`, `󰂺`, `󰍜`, `󰈈`, `󰑐`, `󰖔`, `󰖙`), removing mixed Color Emojis and adding missing leading icons for `Preview Theme Colors`, `theme_picker.sh` schemes, and variant prompts.
- `dotfiles/rofi/{launchpad,modern,theme-picker,wallpaper-grid,wallpaper-picker}.rasi`:
  - Unified `font:` declarations to `"JetBrainsMono Nerd Font ..."` (replacing plain `"JetBrains Mono ..."` and shrunk `"JetBrainsMono Nerd Font Mono ..."`) so Nerd Font PUA glyphs render cleanly without fallback/sizing mismatch.
- `tests/test_regressions.sh`:
  - Added regression guard verifying menu scripts and Rofi `.rasi` themes avoid Color Emojis, missing item icons, and non-Nerd/Mono JetBrains font declarations.

## [2026-12-09]

### Added
- `config/hyprland.yaml`:
  - Added `glow` (CLI/TUI markdown renderer) under `packages.pacman`.
- `dotfiles/hypr/manuals/`:
  - Added offline markdown manuals rendered cleanly with `glow`: `keybindings.md`, `user-manual.md`, `theming-wallpapers.md`, and `cli-and-tui-guide.md`.
- `dotfiles/hypr/scripts/manuals.sh`, `dotfiles/hypr/config/keybinds/personal.lua`, `dotfiles/hypr/scripts/floating_menu.sh`, `dotfiles/hypr/scripts/tui_app.sh`:
  - Added interactive Rofi + `glow` manual viewer (`manuals.sh`, adapting `glow -s light|dark` to active theme mode) bound to `SUPER + K` (Keybindings Guide) and `SUPER + ALT + M` (Manuals Menu), plus entries in Control Center and TUI Applications Hub.
- `dotfiles/hypr/scripts/lib_ui.sh`, `Makefile`:
  - Added shared `launch_term()` and `rofi_dmenu_themed()` helpers, plus `make test-fast` and `fish -n` syntax validation in `make lint`.

### Changed
- `dotfiles/hypr/config/keybinds/{core,utilities,personal}.lua`, `dotfiles/hypr/manuals/keybindings.md`, `README.md`, `dotfiles/hypr/README.md`:
  - Resolved colliding/duplicate bindings (maximize/restore → `SUPER + ALT + Up/Down`, Calcure → `SUPER + ALT + C`, scratchpad move → `SUPER + SHIFT + X`, removed 6 cross-file duplicates).
- `dotfiles/hypr/scripts/{floating_menu,tui_app,spm,manuals,keep_awake,screenshot,ocr_extract,screenrecord}.sh`, `dotfiles/waybar/scripts/{clipboard,power_menu}.sh`:
  - Consolidated terminal launching onto `lib_ui.sh`, propagated `~/.cache/arch-theme/rofi-colors.rasi` across all remaining Rofi popups, and unified Waybar `power_menu.sh` onto `dotfiles/hypr/scripts/power_menu.sh`.
- `dotfiles/waybar/config.jsonc`, `dotfiles/fish/config.fish`, `dotfiles/waybar/scripts/{cliphist,kb_layout,media,updates}.sh`, `scripts/setup_kwallet.sh`:
  - Replaced hardcoded `hwmon4` temperature path with Waybar auto-detection, removed duplicate `vfox activate` calls from `fish/config.fish`, and added `set -euo pipefail` across Waybar/setup scripts.
- `lib/planner.sh`, `tests/test_plan.sh`, `tests/test_regressions.sh`, `IMPROVEMENTS.md`:
  - Added `PACMAN_CONF_PATH` override for pristine `pacman.conf` testing, planner summary arithmetic assertion, duplicate `hl.bind` guard, and synced backlog/documentation.

## [2026-12-07]

### Added
- `scripts/checklist.sh`, `Makefile`, `README.md`:
  - Added read-only pre-flight checklist (`run_preflight_checklist`, `./scripts/checklist.sh`, and `make checklist`) checking Arch OS, non-root/sudo readiness, internet reachability, `/var/lib/pacman/db.lck`, free disk space, required CLI tools (`yq`, `git`, `curl`, `jq`), storage/GPU environment, YAML config validity, target values, and `~/.config/` dotfile backup impact.
- `tests/test_regressions.sh`:
  - Added 3 regression checks verifying clean `dotfiles` checklist execution, non-zero abort on a pacman DB lock blocker, and `install.sh` checklist/`[y/N/p]` integration.

### Changed
- `install.sh`:
  - Wired `run_preflight_checklist` before `require_root` so blockers halt setup before privileged steps, and updated `confirm_install` to offer `Proceed? [y/N/p]` with inline dry-run plan preview (`show_execution_plan`).

## [2026-12-03]

### Added
- `lib/drift.sh`, `bin/arch-postinstall`, `Makefile`:
  - Added `arch-postinstall drift` (`--json`, `--export`) and `make drift` to detect explicitly installed native/AUR packages not declared in `config/*.yaml`.
- `dotfiles/hypr/scripts/power_profile.sh`:
  - Added `powerprofilesctl` switcher (`menu`, `cycle`, `set`, `status`) wired into Control Center (`floating_menu.sh`).
- `config/hyprland.yaml`, `profiles/hyprland.sh`, `lib/planner.sh`, `scripts/check/desktop.sh`:
  - Added configurable `display_manager` support (`none` | `sddm` | `greetd`) across installer, planner, and validation checks.
  - Added `nwg-displays` multi-monitor GUI package, floating window rule (`rules.lua`), and Control Center entry.
- `modules/dotfiles.sh`, `Makefile`:
  - Added `prune_dotfile_backups()` (`MAX_DOTFILE_BACKUPS`, default 3) and `make clean-backups` target.

### Changed
- `modules/flatpak.sh`, `scripts/check/packages.sh`, `lib/checks.sh`:
  - Hardened Flatpak installation (`run_logged`, configurable `FLATPAK_SCOPE`), added global Wayland/GTK theme overrides (`configure_flatpak_overrides`), added `packages.flatpak` + Flathub validation in `check_packages`, and allowlisted `flatpak` in `FIX_CMD_ALLOWED_CMDS`.
- `install.sh`, `bin/arch-postinstall`:
  - Added non-interactive `-y`/`--yes` and `-p`/`--profile NAME` options with CLI forwarding.
- `dotfiles/hypr/scripts/sync_theme.sh`, `toggle_theme.sh`, `dotfiles/hypr/hyprland.lua`, `hyprlock.conf`, `autostart.lua`, `kitty/kitty.conf`, `dotfiles/hypr/scripts/*.sh`:
  - Moved runtime theme outputs into out-of-tree `~/.cache/arch-theme/` so theme toggling and synchronization no longer dirty tracked `dotfiles/` files, while keeping `dotfiles/rofi/*.rasi` and `alacritty.toml` free of optional cache `@import` paths (`-theme-str` override used safely when cached colors exist) and using relative `globinclude runtime-theme*.conf` in `dotfiles/kitty/kitty.conf` with `.gitignore` protection.
- `dotfiles/hypr/hypridle.conf`:
  - Added `playerctl -a pause` to `before_sleep_cmd` prior to locking/suspend.
- `scripts/check/desktop.sh`:
  - Updated notification check to accept either `swaync` or `dunst`, and added `xdg-desktop-portal-gtk` validation.
- `Makefile`:
  - Expanded `make lint` to validate shell syntax (`bash -n`), slot contracts, YAML (`yq`), strict JSON (`jq`), Lua (`luac -p`), and Rofi themes (`rofi -dump-theme`).

## [2026-12-02]

### Added
- `lib/yaml.sh`:
  - Extracted shared YAML parsing layer (`require_yaml_parser`, `yaml_list_get`, `yaml_value_get`, `yaml_list`, `yaml_value`) sourced by both `lib/common.sh` and `modules/core.sh` (backlog item 12).
- `lib/common.sh`:
  - Added `resolve_service_unit()` to preserve exact `.timer`/`.socket`/`.service` suffixes across system and user scopes, and added `json_escape_var()` zero-subshell fast path.
- `config/hyprland.yaml`:
  - Added `wonderwall` (4K/UHD wallpaper browser and downloader) under `packages.aur`.
- `dotfiles/hypr/scripts/wonderwall.sh`:
  - Added WonderWall integration script supporting `open`/`launch`, `apply <path>` (hyprpaper v0.8+ IPC + out-of-tree state persistence), `apply-latest`/`sync`, `ensure-conf`, and `menu`.
- `dotfiles/hypr/config/rules.lua`, `dotfiles/hypr/config/keybinds/personal.lua`, `dotfiles/hypr/scripts/floating_menu.sh`:
  - Added centered floating window rule (`1150x720`) for WonderWall (`^(wonderwall|WonderWall|com\.ktechpit\.wonderwall)$`).
  - Added `SUPER + SHIFT + W` (`wallpaper_picker.sh`) and `SUPER + ALT + W` (`wonderwall.sh`) keybindings.
  - Added `WonderWall (Browse & Download)` entry to the Appearance hub in `floating_menu.sh`.

### Changed
- `dotfiles/hypr/hyprpaper.conf`, `dotfiles/hypr/config/autostart.lua`, `dotfiles/hypr/scripts/wallpaper_picker.sh`, `dotfiles/hypr/scripts/toggle_theme.sh`:
  - Migrated all `hyprpaper` usage to `v0.8+` (`wallpaper`/`reload` IPC and block syntax, removing removed `preload` calls) and moved runtime wallpaper state to `~/.cache/hypr/hyprpaper-state.conf` so tracked dotfiles stay git-clean.
  - Updated `wallpaper_picker.sh` to use Rofi index selection (`-format i`) eliminating basename collisions, deduplicate paths across WonderWall download directories, and delegate application to `wonderwall.sh apply`.
- `dotfiles/hypr/scripts/{about_pc,check_updates,clipboard,os_age,power_menu,toggle_theme,wallpaper_picker}.sh`:
  - Enforced `set -euo pipefail` with proper interactive/optional command guards.
- `lib/planner.sh`, `modules/services.sh`, `scripts/check/systemd.sh`, `lib/checks.sh`, `install.sh`:
  - Added single-pass `systemctl` unit/active caches and exact unit-suffix resolution in `lib/planner.sh`, `--user` `.timer`/`.socket` + linger awareness in `modules/services.sh`, zero-fork `json_escape_var` serialization in `render_plan_json`/`render_json`, and expanded `install.sh` confirmation details.

### Removed
- `dotfiles/hypr/wallpaper.sh`:
  - Removed obsolete unused `awww-daemon` script replaced by `hyprpaper` and `wonderwall.sh`.

## [2026-11-24]

### Changed
- `dotfiles/hypr/config/looknfeel.lua`, `dotfiles/hypr/theme.lua`, `dotfiles/hypr/themes/presets/*.lua`:
  - Added `ignore_alpha = 0.5` to the `rofi` layer rule (`hl.layer_rule({ match = { namespace = "rofi" }, blur = true, ignore_alpha = 0.5 })`) across base config, themes, and all 16 presets. Prevents Hyprland from blurring Rofi's full-screen transparent layer surface and eliminates the unwanted full-screen dark frosted background effect.
- `dotfiles/waybar/config.jsonc`:
  - Updated the application launcher icon click handler from raw `rofi -show drun` to `~/.config/hypr/scripts/app_launcher.sh` to ensure consistent themed launcher execution with Recent Apps and All Apps navigation.

### Fixed
- `dotfiles/rofi/launcher.rasi`, `dotfiles/rofi/spotlight.rasi`, `dotfiles/rofi/glassmorphism-power.rasi`:
  - Added baseline fallback variable declarations (`border-glass`, `bg-hover`, `bg-card`, `border`) preceding `@import` directives. Ensures theme validation succeeds without popup warnings even if `colors.rasi` is unlinked or omits extended glass variables.
- `dotfiles/rofi/colors-*.rasi`:
  - Added `border-glass`, `bg-hover`, and `bg-card` across all 14 color palette files (`catppuccin-dark/light`, `dark/light`, `everforest-dark/light`, `gruvbox-dark/light`, `nord-dark/light`, `rose-pine-dark/light`, `tokyonight-dark/light`). Resolves Rofi startup validation failure (`Validating the theme failed: the variable 'border-glass' in 'inputbar/message { border-color: var(border-glass);}' failed to resolve`) when switching themes.
- `dotfiles/rofi/spotlight.rasi`:
  - Removed unsupported CSS `box-shadow:` with `inset` and invalid pseudo-selector `element:hover`, resolving theme parser failures (`Failed to parse theme: "spotlight.rasi"`) that caused Rofi to fall back to the unconstrained built-in default theme.
- `dotfiles/hypr/config/rules.lua`:
  - Added floating and centering window rules for `^(Rofi|rofi)$` to guarantee that Rofi always floats and never gets tiled across the entire workspace if launched in XWayland or standard window mode.

## [2026-11-23]

### Changed
- `dotfiles/hypr/config/looknfeel.lua`, `dotfiles/hypr/theme.lua`, `dotfiles/hypr/themes/presets/glassmorphism-*.lua`:
  - Added `ignore_alpha = 0.5` to Waybar layer rules (`hl.layer_rule({ match = { namespace = "waybar" }, blur = true, ignore_alpha = 0.5 })`) to eliminate the rectangular dark blurred background box/shadow cast across the top of the screen around Waybar's transparent layer surface.
- `dotfiles/waybar/style.css`:
  - Removed drop shadow effects (`box-shadow: none;`) around the Waybar root window and floating module pill containers (`.modules-left`, `.modules-center`, `.modules-right`) for a flat, clean aesthetic.

### Fixed
- `modules/system.sh`:
  - Resolved fatal UFW installation abort (`No SSH allow rule present after applying defaults`): `ufw_has_rule_ssh()` now inspects staged rules via `ufw show added` and `/etc/ufw/user.rules` in addition to `ufw status`, correctly detecting pre-configured SSH allow rules when UFW is inactive.
  - Resolved ZRAM device configuration restart crash (`Device or resource busy (os error 16)`): `setup_zram()` now safely deactivates active swap on `/dev/zram0` and stops `dev-zram0.swap` before restarting `systemd-zram-setup@zram0.service`.
- `config/hyprland.yaml`:
  - Added missing `libnotify` package dependency under `Screenshot & Screen Recording` to ensure `notify-send` is installed for all desktop script notifications.
  - Replaced obsolete package `rofi-wayland` with official repository package `rofi` (v2.x with native Wayland support).
  - Replaced package name `ttf-font-awesome` with official `otf-font-awesome`.
  - Removed deprecated/obsolete package references `mesa-vdpau`, `libva-mesa-driver` (integrated into modern `mesa`), and `libspa-0.2-bluetooth` (provided by `pipewire-audio`), preventing Pacman transaction batch aborts during installation.
- `dotfiles/hypr/scripts/ocr_extract.sh`:
  - Added resilient `notify()` helper and removed `notify-send` from fatal dependency checks, allowing headless and CLI OCR extraction to stdout and Wayland clipboard (`wl-copy`) to succeed cleanly without requiring an active notification daemon.
- `dotfiles/hypr/scripts/screenshot.sh`:
  - Fixed XDG Pictures directory fallback logic to default to `$HOME/Pictures/Screenshots` when `xdg-user-dir PICTURES` returns `$HOME` or is uninitialized.
  - Deferred screenshot directory creation (`mkdir -p`) to active capture handlers, preventing unnecessary filesystem operations during help or mode dispatch.
  - Wrapped notification calls in a safe check to ensure screenshots are saved and copied to clipboard even if `notify-send` is not present.
- `dotfiles/hypr/scripts/screenrecord.sh`:
  - Fixed XDG Videos directory fallback logic to default to `$HOME/Videos/Recordings` when `xdg-user-dir VIDEOS` returns `$HOME` or is uninitialized.
  - Moved recordings directory creation (`mkdir -p`) into `start_recording`, enabling read-only commands (`screenrecord.sh status` and `--help`) to execute cleanly without attempting directory creation.
  - Added resilient notification helper and safe `STATE_DIR` initialization.

## [2026-11-13]

### Fixed
- `dotfiles/waybar/config.jsonc`:
  - Resolved negative speed and garbage/overflow bandwidth anomalies (`18446744073709551615 b/s` / `16 Eb/s`) in the `network` speed meter: explicitly configured `"interface": "wlan0"` to prevent auto-detection from alternating across virtual and Docker bridge interfaces (`docker0`, `br-*`, `veth*`), ensuring clean and monotonic byte-counter delta calculations.
  - Added `:i` integer format modifier to `format-wifi` and `format-ethernet` bandwidth tokens (`{bandwidthUpBits:i}` and `{bandwidthDownBits:i}`) in the `network` module to eliminate fluctuating floating-point decimals and prevent bar layout jitter.

## [2026-11-12]

### Fixed
- `dotfiles/hypr/scripts/keep_awake.sh`:
  - Resolved UI defect in Custom Duration selection: replaced empty `rofi -dmenu` prompt (which rendered an awkward blank element in listview) with a dedicated `custom_duration_menu` sub-menu.
  - Added extended duration presets (`10m`, `20m`, `45m`, `90m`, `3h`, `5h`, `6h`, `12h`, `24h`) and seamless return navigation (`󰌍  Back to Keep Awake Menu`).
  - Enabled direct duration typing: entering any custom interval (e.g. `45m`, `1h30m`, `2.5h`) directly in the entry field in either the main menu or the sub-menu now automatically parses and activates Keep Awake.
  - Overhauled manual duration entry prompt (`prompt_custom_duration`) using `-theme-str` override to disable listview and provide a clean single-line dialog with contextual placeholder text.
  - Added support for decimal hour durations (e.g. `1.5h`, `0.5h`, `2.5h`) in `parse_duration` and visual desktop warnings via `notify-send` on invalid inputs.

## [2026-11-11]

### Added
- **Keep Awake — System Sleep Inhibitor** (`dotfiles/hypr/scripts/keep_awake.sh`): Temporarily prevents system sleep and suspend for a configurable period while allowing display power-saving timeouts to function normally:
  - Inhibits system sleep/suspend via `systemd-inhibit --what=sleep:handle-suspend-key:handle-lid-switch --mode=block` without modifying systemd or hypridle configuration files.
  - Keeps system awake while allowing the screen/monitor to dim and turn off automatically per existing DPMS settings.
  - Dynamic duration parser supporting flexible intervals: `15m`, `30m`, `1h`, `2h`, `4h`, `90m`, `1h30m`, and integer minutes.
  - Interactive Rofi duration picker (`keep_awake.sh menu`) with quick presets, custom duration prompt, live remaining countdown, and extension actions (+30m, +1h, +2h).
  - Immediate manual deactivation (`keep_awake.sh off`) and toggle support (`keep_awake.sh toggle`).
  - Automatic expiration with desktop notifications (`notify-send`) and automatic restoration of default sleep behavior.
  - Waybar status module (`custom/keep_awake`) displaying dynamic time-remaining indicator (`󰅶 45m`), distinct active/inactive styles, left-click menu, right-click toggle, and instant signal updates via `RTMIN+8`.
  - SwayNC Notification Center integration: added dedicated `󰅶 Awake` dropdown menu in `menubar#tools` with quick duration triggers.
  - Control Center integration: added "Keep System Awake" action to Quick Controls and Power & Session menus in `dotfiles/hypr/scripts/floating_menu.sh` and `power.json`.
  - Manual suspend protection in `dotfiles/hypr/scripts/session.sh`: checks inhibitor state before executing `systemctl suspend` to prevent accidental sleep.
  - User keybinding integration: mapped `SUPER + ALT + A` across `utilities.lua`, `personal.lua`, `config/user.yaml`, and `generate_user_bindings.sh`.

## [2026-11-08]

### Changed
- `dotfiles/waybar/scripts/clipboard.sh`:
  - Overhauled hover tooltip and alt text format with rich GTK/Pango markup, clear visual hierarchy, and distinct empty/active states.
  - Added live preview of up to 3 recent clipboard clips with automated `@html` entity escaping, whitespace normalization, and clean truncation.
  - Added `alt` text field (`Empty` / `${count} items`) and context-aware CSS classes (`active`, `empty`, `disabled`) to the Waybar JSON payload.
  - Expanded the middle-click clipboard action menu to integrate OCR screen text extraction (`ocr_extract.sh`) alongside Clipse manager and history clearing.

## [2026-11-07]

### Changed
- `dotfiles/hypr/scripts/app_launcher.sh`:
  - Limited recent applications displayed on launch to 5 (`MAX_RECENT=5`), ensuring the "View All Applications" action button is always immediately visible without scrolling.
  - Removed duplicate text arrow icon (`󰌍`) from "Back to Recent Applications", retaining a single clean SVG arrow icon from the system icon theme (`go-previous`).
  - Removed redundant prefix icon from "View All Applications" for clean alignment with the desktop icon slot.
  - Switched message header strings to theme-adaptive semantic markup (`<b>`, `<small>`) instead of hardcoded hex colors to adapt seamlessly to both dark and light palettes.
- `dotfiles/rofi/launcher.rasi`:
  - Enhanced design with accent-tinted 1px borders (`@border`), 18px radius, and jitter-free 1px transparent base borders on elements.
  - Styled message header with a subtle frosted glass pill background (`@bg-alt`, 10px radius) for visual balance.
  - Refined action button icon sizing (26px) and contrast states for seamless navigation feedback.

## [2026-11-06]

### Added
- **Modern Rofi Application Launcher** (`app_launcher.sh` + `launcher.rasi`): Clean, minimal, and responsive application launcher powered by Rofi script mode:
  - Defaults to displaying Most Recently Used (MRU) applications on open for fast, uncluttered access.
  - Prominent "View All Applications" action switches seamlessly to the complete installed applications catalog.
  - "Back to Recent" action allows quick return to the MRU view.
  - Automatic usage tracking dynamically elevates launched applications to the top of the recent list.
  - Rich search indexing matching `.desktop` names, generic names, localized comments, and category keywords.
  - Keyboard shortcut `Shift + Delete` allows instant removal of entries from launcher history.
  - Pre-seeded default application recommendations on clean installations.
  - Dedicated glassmorphic theme (`dotfiles/rofi/launcher.rasi`) featuring a 2-column grid and theme variable integration.
  - Keybindings mapped to `SUPER + Space` and `SUPER + R` across Hyprland configurations.
- **Screenshot OCR Text Extraction Engine** (`ocr_extract.sh`): Extract and copy text from screen captures directly to the Wayland clipboard (`wl-copy`) using the Tesseract OCR engine:
  - Interactive area selection mode (`slurp`), full screen capture (`grim`), active focused window capture (`hyprctl activewindow`), specific display output capture, and an interactive Rofi menu selector.
  - Hyprland keybindings: `SUPER + Shift + O` (area selection), `SUPER + Ctrl + O` (entire screen), `SUPER + Alt + O` (active window), and `SUPER + Alt + Print` (OCR menu).
- **Screenshot CLI & Menu OCR Subcommands** (`screenshot.sh`): Extended screenshot script with `ocr`, `ocr-area`, `ocr-screen`, `ocr-window`, `ocr-display`, `ocr-active`, and `ocr-menu` modes, and integrated OCR options directly into the screenshot Rofi selector menu.
- **Notification Center & Control Center OCR Integration**:
  - SwayNC quick actions grid button (`󰚢 OCR Text`) in `dotfiles/swaync/config.json`.
  - SwayNC tools menubar dropdown (`menubar#tools`) featuring a dedicated `󰚢 OCR Tool` menu with Area, Active Window, and Full Screen actions.
  - Quick Controls hub integration in `dotfiles/hypr/scripts/floating_menu.sh`.
- **User Keybinding Mapping for OCR** (`config/user.yaml` + `generate_user_bindings.sh`): Added user-configurable `ocr_area` and `ocr_screen` bindings.

### Changed
- `dotfiles/hypr/config/keybinds/core.lua`: Bound application launcher to `app_launcher.sh` for `SUPER + Space`.
- `dotfiles/hypr/config/programs.lua`: Updated primary `programs.menu` definition to invoke `app_launcher.sh`.
- `dotfiles/swaync/config.json`: Optimized tools menubar layout and styling for enhanced dropdown menu visibility.
- `.gitignore`: Comprehensive review and overhaul to prevent symlinked dotfiles runtime/state leaks (dynamic keybinding overrides, crash reports, TUI journal databases, Clipse history, Calcure backups, file manager logs), add local user override patterns (`*.local.yaml`, `.env.local`), expand editor/IDE coverage (Neovim ShaDa/swap, Cursor, VSCode, JetBrains), and ignore Linux core dumps and packaging artifacts.

### Fixed
- `dotfiles/rofi/launcher.rasi`: Resolved Rofi RASI parser syntax errors caused by unsupported CSS `box-shadow` property and invalid `:hover` pseudo-class, replacing them with standard Rofi state classes (`element selected.normal`, `element normal.active`).

## [2026-11-05]

### Added
- **SPM (Simple Package Manager) Integration** (`spm.sh`): Added wrapper and launcher for `spm-arch` ([adelmonte/Simple_Package_Manager](https://github.com/adelmonte/Simple_Package_Manager)), an interactive visual Arch Linux package browser and manager powered by `fzf`.
  - Added AUR dependency `spm-arch` to `config/hyprland.yaml`.
  - Keybinding `SUPER + Shift + P` mapped in `dotfiles/hypr/config/keybinds/personal.lua`.
  - Integrated into Control Center quick menus.
- **TUI Applications Hub** (`tui_app.sh`): Central launcher and interactive Rofi picker for terminal user interface applications:
  - Supported TUI applications: SPM, btop, lazygit, lazydocker, yazi, calcure, tui-journal, posting, wiremix, impala, bluetui, and zellij.
  - Keybinding `SUPER + Alt + P` mapped in `dotfiles/hypr/config/keybinds/personal.lua`.
  - Dedicated TUI Applications sub-menu in Control Center (`floating_menu.sh`).

## [2026-11-04]

### Added
- **Unified Session Manager** (`session.sh`): Central entry point for handling `logout`, `lock`, `suspend`, `reboot`, and `poweroff`. Keybindings, power menus, and floating menu actions delegate to this script.
- **Data-Driven Power Menu** (`menus/power.json`): Power/session menu entries defined in structured JSON format. Refactored both Hyprland (`dotfiles/hypr/scripts/power_menu.sh`) and Waybar (`dotfiles/waybar/scripts/power_menu.sh`) power menus to parse `power.json` via `jq`.
- **Global Theme Synchronization** (`sync_theme.sh`): Multi-component theme sync utility to re-synchronize SwayNC, Waybar, Rofi, Kitty, Alacritty, Hyprland, and Hyprlock to the active theme state. Supports `--status`, `--validate`, `--component <name>`, and `--all`.
- **Theme Preview CLI** (`preview_theme.sh`): Generates an HTML color swatch preview page for any scheme and mode with browser preview, scheme comparison, and palette listing.
- **User-Configurable Keybindings** (`config/user.yaml` + `generate_user_bindings.sh`): Allows overriding default keybindings (logout, lock, power menu, OCR, etc.) via user configuration compiled into Lua.
- **Repository Quality & Governance**:
  - Pre-commit hook note: local `.git/hooks/pre-commit` is untracked by Git (install manually to run `lint_check_slots.sh` + `shellcheck` before commits).
  - Project architecture roadmap (`docs/roadmap.md`): Implementation phase and milestones tracker.

### Changed
- `dotfiles/hypr/scripts/floating_menu.sh`: Power & Session section delegates all actions to `session.sh`. Added "Preview Theme Colors" and "Sync Theme" entries to the Appearance sub-menu.
- `dotfiles/hypr/scripts/notification_center.sh`: Sourcing and `sync` action delegates to `sync_theme.sh --component swaync` with inline fallback.
- `dotfiles/hypr/config/keybinds/utilities.lua`: Logout keybinding updated to invoke `session.sh logout`.
- `docs/archive/hypr/additional-bindings.conf`: Fallback logout keybinding updated to `session.sh logout`.
- Documentation updated across `README.md`, `dotfiles/hypr/README.md`, `dotfiles/waybar/README.md`, and `dotfiles/swaync/README.md`.

### Removed
- `dotfiles/swaync/style-dark.css` and `style-light.css`: Removed redundant duplicate copies of `style.css`; theme customization is handled exclusively through `colors-*.css`.

### Fixed
- `tests/test_plan.sh`: Fixed test assertion for already-installed package NOOP operations.
- `lib/planner.sh` & `modules/core.sh`: Enhanced command quoting and error status checks.

## [2026-10-30]

### Added
- **SwayNC Theme Switcher Integration**: Integrated SwayNC notification center color scheme switching with modular CSS variables and real-time reload.

### Changed
- **Session Logout**: Replaced `hyprctl exit` with `loginctl terminate-user` for clean PAM session termination and proper resource cleanup.

## [2026-10-21]

### Added
- **Screen Recording Suite**: Added screen recording capabilities using `wf-recorder` with configurable audio capture, interactive area/monitor selection, Hyprland keybindings, status notifications, and SwayNC status widgets.

## [2026-10-20]

### Added
- **Rosé Pine Theme**: Added Rosé Pine color scheme palette variants across desktop components.
- **Screenshot Tool Suite**: Integrated screenshot workflow utilizing `grim`, `slurp`, and `swappy` with area, window, and full screen modes.

### Changed
- **SwayNC Layout**: Updated notification center quick action buttons grid layout and interactive button styles.

## [2026-10-05]

### Added
- **NCDU Disk Usage Analyzer**: Integrated `ncdu` terminal disk analyzer with dedicated menu options and keybinds.

### Changed
- **Glassmorphic Floating Quick Menu**: Redesigned floating settings menu with glassmorphic styling, enhanced icons, and robust script fallbacks.

## [2026-09-29]

### Added
- **Clipse Clipboard Manager**: Migrated clipboard management from `cliphist` to `clipse`, providing a modern TUI clipboard manager with floating window rules.

### Fixed
- **Engine Reliability**: Resolved 11 silent-failure defects in the post-install engine and verification test suite.

## [2026-09-17]

### Added
- **Declarative Plan & Dry-Run Mode**: Implemented `bin/arch-postinstall plan` for pre-execution inspection of planned system changes without mutating the host.
- Comprehensive automated plan testing suite (`tests/test_plan.sh`).

## [2026-08-26]

### Added
- **System Hardening & Optimization**: Added ZRAM swap configuration, Btrfs subvolume layout optimization, and UFW firewall profile setup.
- **Interactive Doctor Remediation**: Added `doctor --fix` interactive system remediation engine.

## [2026-08-12]

### Added
- **System Check & Health Framework**: Modular diagnostics framework (`scripts/check/*.sh`, `bin/arch-postinstall check/health`) with automated test suite and CLI runner.
- **Waybar MPRIS Media Controller**: Hover-expanding media controller widget for Waybar.
- **Catppuccin Mocha Color Theme**: System-wide theme styling across window manager and status bar.

## [2026-08-11]

### Changed
- **Modular Lua Hyprland Architecture**: Refactored static Hyprland configuration into a modular Lua-based structure (`hyprland.lua`, `config/*.lua`) leveraging Hyprland 0.55+ Lua configuration bindings.

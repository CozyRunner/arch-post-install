#!/usr/bin/env bash
# ╔══════════════════════════════════════════════════════════════╗
# ║               Global Theme Sync (Out-of-Tree)               ║
# ║   Re-synchronize all UI components to ~/.cache/arch-theme/  ║
# ╚══════════════════════════════════════════════════════════════╝
#
# Usage:
#   sync_theme.sh              # sync all components into ~/.cache/arch-theme
#   sync_theme.sh --init       # seed missing cache files on startup (fast no-op if present)
#   sync_theme.sh --status     # print current theme state
#   sync_theme.sh --validate   # check all color files exist
#   sync_theme.sh --component swaync   # sync only one component
#
# Writes generated theme files inside ~/.cache/arch-theme/ rather than overwriting
# tracked files under dotfiles/, keeping the git working tree clean.
#
# Components synced:
#   swaync, waybar, rofi, kitty, alacritty, hyprland, hyprlock, ohmyposh, fish, gtk

set -euo pipefail

# ── Config paths ──────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DOTFILES="$(cd "$SCRIPT_DIR/../.." 2>/dev/null && pwd || true)"

_resolve_dir() {
    local primary="$1" fallback="$2"
    if [[ -d "$primary" ]]; then
        echo "$primary"
    elif [[ -n "$REPO_DOTFILES" && -d "$REPO_DOTFILES/$fallback" ]]; then
        echo "$REPO_DOTFILES/$fallback"
    else
        echo "$primary"
    fi
}

SWAYNC_DIR="$(_resolve_dir "${XDG_CONFIG_HOME:-$HOME/.config}/swaync" "swaync")"
WAYBAR_DIR="${WAYBAR_DIR:-$(_resolve_dir "${XDG_CONFIG_HOME:-$HOME/.config}/waybar" "waybar")}"
ROFI_DIR="$(_resolve_dir "${XDG_CONFIG_HOME:-$HOME/.config}/rofi" "rofi")"
KITTY_DIR="$(_resolve_dir "${XDG_CONFIG_HOME:-$HOME/.config}/kitty" "kitty")"
ALACRITTY_DIR="$(_resolve_dir "${XDG_CONFIG_HOME:-$HOME/.config}/alacritty" "alacritty")"
HYPR_DIR="$(_resolve_dir "${XDG_CONFIG_HOME:-$HOME/.config}/hypr" "hypr")"
OHMYPOSH_DIR="$(_resolve_dir "${XDG_CONFIG_HOME:-$HOME/.config}/ohmyposh" "ohmyposh")"
FISH_DIR="$(_resolve_dir "${XDG_CONFIG_HOME:-$HOME/.config}/fish" "fish")"
THEME_PRESETS="$HYPR_DIR/themes/presets"

THEME_CACHE_DIR="${THEME_CACHE_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/arch-theme}"

# ── State ─────────────────────────────────────────────────────
MODE=$(cat "${XDG_CACHE_HOME:-$HOME/.cache}/theme_mode" 2>/dev/null || echo "dark")
SCHEME=$(cat "${XDG_CACHE_HOME:-$HOME/.cache}/theme_scheme" 2>/dev/null || echo "glassmorphism")

ensure_cache_dir() {
    mkdir -p "$THEME_CACHE_DIR" 2>/dev/null || true
}

# Try scheme-specific file first, then generic mode fallback
resolve_file() {
    local dir="$1" prefix="$2" ext="$3"
    if [[ -f "$dir/${prefix}-${SCHEME}-${MODE}.${ext}" ]]; then
        echo "${prefix}-${SCHEME}-${MODE}.${ext}"
    elif [[ -f "$dir/${prefix}-${MODE}.${ext}" ]]; then
        echo "${prefix}-${MODE}.${ext}"
    else
        echo ""
    fi
}

# Resolve the best installed icon theme matching active SCHEME and MODE
resolve_icon_theme() {
    local scheme="${1:-$SCHEME}"
    local mode="${2:-$MODE}"
    local -a candidates=()

    case "${scheme}:${mode}" in
        gruvbox:light)    candidates=("Gruvbox-Plus-Light" "Papirus-Light" "breeze" "Adwaita") ;;
        gruvbox:dark)     candidates=("Gruvbox-Plus-Dark" "Papirus-Dark" "breeze-dark" "Adwaita") ;;
        catppuccin:light) candidates=("Catppuccin-Latte" "Papirus-Light" "breeze" "Adwaita") ;;
        catppuccin:dark)  candidates=("Catppuccin-Mocha" "Papirus-Dark" "breeze-dark" "Adwaita") ;;
        tokyonight:light) candidates=("TokyoNight-Light" "Papirus-Light" "breeze" "Adwaita") ;;
        tokyonight:dark)  candidates=("TokyoNight-SE" "TokyoNight" "Papirus-Dark" "breeze-dark" "Adwaita") ;;
        everforest:light) candidates=("Everforest-Light" "Papirus-Light" "breeze" "Adwaita") ;;
        everforest:dark)  candidates=("Everforest-Dark" "Papirus-Dark" "breeze-dark" "Adwaita") ;;
        nord:light)       candidates=("Nordzy" "Papirus-Light" "breeze" "Adwaita") ;;
        nord:dark)        candidates=("Nordzy-dark" "Papirus-Dark" "breeze-dark" "Adwaita") ;;
        rose-pine:light)  candidates=("Rose-Pine-Dawn" "Papirus-Light" "breeze" "Adwaita") ;;
        rose-pine:dark)   candidates=("Rose-Pine" "Papirus-Dark" "breeze-dark" "Adwaita") ;;
        *:light)          candidates=("Papirus-Light" "breeze" "Adwaita") ;;
        *)                candidates=("Papirus-Dark" "breeze-dark" "Adwaita") ;;
    esac

    local theme
    for theme in "${candidates[@]}"; do
        if [[ -d "/usr/share/icons/${theme}" || -d "${HOME}/.local/share/icons/${theme}" ]]; then
            echo "${theme}"
            return 0
        fi
    done

    if [[ "${mode}" == "light" ]]; then
        echo "Papirus-Light"
    else
        echo "Papirus-Dark"
    fi
}

# Resolve the best installed GTK3 theme matching active MODE
resolve_gtk_theme() {
    local mode="${1:-$MODE}"
    local -a candidates=()
    if [[ "${mode}" == "light" ]]; then
        candidates=("adw-gtk3" "Adwaita" "Default")
    else
        candidates=("adw-gtk3-dark" "Adwaita-dark" "adw-gtk3" "Default")
    fi

    local theme
    for theme in "${candidates[@]}"; do
        if [[ -d "/usr/share/themes/${theme}" || -d "${HOME}/.local/share/themes/${theme}" || -d "${HOME}/.themes/${theme}" ]]; then
            echo "${theme}"
            return 0
        fi
    done

    if [[ "${mode}" == "light" ]]; then
        echo "Default"
    else
        echo "Default"
    fi
}

# Update or append a single key=value under [Settings] in a GTK settings.ini file
_set_ini_key() {
    local file="$1" key="$2" val="$3"
    mkdir -p "$(dirname "$file")" 2>/dev/null || true
    if [[ ! -f "$file" ]]; then
        printf '[Settings]\n%s=%s\n' "$key" "$val" > "$file"
        return 0
    fi
    if grep -q "^${key}=" "$file"; then
        local tmp
        tmp="$(mktemp)"
        awk -v k="$key" -v v="$val" 'BEGIN{FS=OFS="="} $1==k {$0=k"="v} {print}' "$file" > "$tmp"
        mv "$tmp" "$file"
    else
        if grep -q '^\[Settings\]' "$file"; then
            printf '%s=%s\n' "$key" "$val" >> "$file"
        else
            printf '\n[Settings]\n%s=%s\n' "$key" "$val" >> "$file"
        fi
    fi
}

# Build a standalone GTK stylesheet in THEME_CACHE_DIR with chosen colors prepended
build_gtk_cache_style() {
    local src_dir="$1" color_file="$2" out_name="$3"
    ensure_cache_dir
    local out_path="$THEME_CACHE_DIR/$out_name"
    local style_file="$src_dir/style.css"
    if [[ -n "$color_file" && -f "$src_dir/$color_file" && -f "$style_file" ]]; then
        {
            cat "$src_dir/$color_file"
            echo ""
            grep -vE '^@import[[:space:]]+"colors\.css";' "$style_file"
        } > "$out_path"
        return 0
    fi
    return 1
}

# ── Component sync functions ─────────────────────────────────

# Launch a Wayland GUI daemon detached from the caller's session/tty
_launch_wayland_bg() {
    local bin="$1"
    shift
    if [[ -z "${WAYLAND_DISPLAY:-}" ]]; then
        local sock="" candidate
        for candidate in "/run/user/$(id -u)"/wayland-*; do
            [[ -e "$candidate" && "$candidate" != *.lock ]] || continue
            sock="$candidate"
            break
        done
        if [[ -n "$sock" ]]; then
            WAYLAND_DISPLAY="$(basename "$sock")"
            export WAYLAND_DISPLAY
        fi
    fi
    if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        if command -v setsid &>/dev/null; then
            setsid -f "$bin" "$@" >/dev/null 2>&1 </dev/null || true
        else
            nohup "$bin" "$@" >/dev/null 2>&1 </dev/null &
        fi
    fi
}

sync_swaync() {
    echo "SwayNC:"
    local src
    src=$(resolve_file "$SWAYNC_DIR" "colors" "css")
    if build_gtk_cache_style "$SWAYNC_DIR" "$src" "swaync-style.css"; then
        echo "  ✓ swaync-style.css ← $src"
    else
        echo "  ✗ swaync-style.css — no matching file found"
    fi
    if pgrep -x swaync >/dev/null 2>&1; then
        if grep -q "swaync-style\.css" < <(pgrep -xa swaync 2>/dev/null); then
            swaync-client -rs 2>/dev/null || swaync-client -R 2>/dev/null || true
        else
            pkill -x swaync 2>/dev/null || true
            sleep 0.2
            _launch_wayland_bg swaync -s "$THEME_CACHE_DIR/swaync-style.css"
        fi
    fi
}

sync_waybar() {
    echo "Waybar:"
    local src waybar_mode cfg_file
    src=$(resolve_file "$WAYBAR_DIR" "colors" "css")
    waybar_mode=$(tr -d '[:space:]' < "${XDG_CACHE_HOME:-$HOME/.cache}/waybar_mode" 2>/dev/null || echo "pro")
    [[ "$waybar_mode" == "minimal" ]] || waybar_mode="pro"

    if [[ "$waybar_mode" == "minimal" && -f "$WAYBAR_DIR/config-minimal.jsonc" ]]; then
        cfg_file="$WAYBAR_DIR/config-minimal.jsonc"
    else
        cfg_file="$WAYBAR_DIR/config.jsonc"
    fi

    if build_gtk_cache_style "$WAYBAR_DIR" "$src" "waybar-style.css"; then
        if [[ "$waybar_mode" == "minimal" && -f "$WAYBAR_DIR/style-minimal.css" ]]; then
            {
                echo ""
                cat "$WAYBAR_DIR/style-minimal.css"
            } >> "$THEME_CACHE_DIR/waybar-style.css"
        fi
        echo "  ✓ waybar-style.css ← $src (mode: $waybar_mode)"
    else
        echo "  ✗ waybar-style.css — no matching file found"
    fi

    if pgrep -x waybar >/dev/null 2>&1; then
        local cmdline
        cmdline="$(pgrep -xa waybar 2>/dev/null || true)"
        if [[ "$cmdline" == *"waybar-style.css"* && ( ( "$waybar_mode" == "pro" && "$cmdline" != *"config-minimal.jsonc"* ) || ( "$waybar_mode" == "minimal" && "$cmdline" == *"config-minimal.jsonc"* ) ) ]]; then
            pkill -SIGUSR2 waybar 2>/dev/null || true
        else
            pkill -x waybar 2>/dev/null || true
            sleep 0.2
            _launch_wayland_bg waybar -c "$cfg_file" -s "$THEME_CACHE_DIR/waybar-style.css"
        fi
    fi
}

sync_rofi() {
    echo "Rofi:"
    ensure_cache_dir
    local src icon_theme
    src=$(resolve_file "$ROFI_DIR" "colors" "rasi")
    icon_theme=$(resolve_icon_theme "$SCHEME" "$MODE")
    if [[ -n "$src" && -f "$ROFI_DIR/$src" ]]; then
        {
            cat "$ROFI_DIR/$src"
            printf '\nconfiguration {\n    icon-theme: "%s";\n}\n' "$icon_theme"
        } > "$THEME_CACHE_DIR/rofi-colors.rasi"
        echo "  ✓ rofi-colors.rasi ← $src (icons: $icon_theme)"
    else
        echo "  ✗ rofi-colors.rasi — no matching file found"
    fi
}

sync_kitty() {
    echo "Kitty:"
    ensure_cache_dir
    local src=""
    if [[ -f "$KITTY_DIR/${SCHEME}-${MODE}.conf" ]]; then
        src="${SCHEME}-${MODE}.conf"
    elif [[ -f "$KITTY_DIR/${MODE}-theme.conf" ]]; then
        src="${MODE}-theme.conf"
    fi
    if [[ -n "$src" && -f "$KITTY_DIR/$src" ]]; then
        cp "$KITTY_DIR/$src" "$THEME_CACHE_DIR/kitty-theme.conf"
        local cfg_kitty_dir="${XDG_CONFIG_HOME:-$HOME/.config}/kitty"
        if [[ -d "$cfg_kitty_dir" ]]; then
            ln -sfn "$THEME_CACHE_DIR/kitty-theme.conf" "$cfg_kitty_dir/runtime-theme.conf"
        fi
        echo "  ✓ kitty-theme.conf ← $src"
    else
        echo "  ✗ kitty-theme.conf — no matching file found"
    fi
    pkill -SIGUSR1 kitty 2>/dev/null || pkill -SIGUSR2 kitty 2>/dev/null || true
}

sync_alacritty() {
    echo "Alacritty:"
    ensure_cache_dir
    local src=""
    if [[ -f "$ALACRITTY_DIR/themes/${SCHEME}-${MODE}.toml" ]]; then
        src="themes/${SCHEME}-${MODE}.toml"
    elif [[ -f "$ALACRITTY_DIR/themes/${MODE}.toml" ]]; then
        src="themes/${MODE}.toml"
    fi
    if [[ -n "$src" && -f "$ALACRITTY_DIR/$src" ]]; then
        cp "$ALACRITTY_DIR/$src" "$THEME_CACHE_DIR/alacritty-theme.toml"
        cp "$ALACRITTY_DIR/$src" "$ALACRITTY_DIR/runtime-theme.toml" 2>/dev/null || true
        echo "  ✓ alacritty-theme.toml ← $src"
        touch "$ALACRITTY_DIR/alacritty.toml" 2>/dev/null || true
    else
        echo "  ✗ alacritty-theme.toml — no matching file found"
    fi
}

sync_hyprland() {
    echo "Hyprland:"
    ensure_cache_dir
    local src=""
    if [[ -f "$THEME_PRESETS/${SCHEME}-${MODE}.lua" ]]; then
        src="${SCHEME}-${MODE}.lua"
    elif [[ -f "$THEME_PRESETS/${MODE}.lua" ]]; then
        src="${MODE}.lua"
    fi
    if [[ -n "$src" ]]; then
        cp "$THEME_PRESETS/$src" "$THEME_CACHE_DIR/theme.lua"
        echo "  ✓ theme.lua ← presets/$src"
    else
        echo "  ✗ theme.lua — no matching preset found"
    fi
    hyprctl reload 2>/dev/null || true
}

sync_hyprlock() {
    echo "Hyprlock:"
    ensure_cache_dir
    local src
    src=$(resolve_file "$HYPR_DIR" "hyprlock-colors" "conf")
    if [[ -n "$src" && -f "$HYPR_DIR/$src" ]]; then
        cp "$HYPR_DIR/$src" "$THEME_CACHE_DIR/hyprlock-colors.conf"
        echo "  ✓ hyprlock-colors.conf ← $src"
    else
        echo "  ✗ hyprlock-colors.conf — no matching file found"
    fi
}

sync_ohmyposh() {
    echo "Oh My Posh:"
    ensure_cache_dir
    local base_src="theme.json"
    if [[ "$MODE" == "light" && -f "$OHMYPOSH_DIR/latte.omp.json" ]]; then
        base_src="latte.omp.json"
    fi

    local scheme_file="$OHMYPOSH_DIR/${SCHEME}-${MODE}.omp.json"
    local palettes_file="$OHMYPOSH_DIR/palettes.json"
    if [[ -f "$scheme_file" ]]; then
        cp "$scheme_file" "$THEME_CACHE_DIR/ohmyposh.omp.json"
        echo "  ✓ ohmyposh.omp.json ← ${SCHEME}-${MODE}.omp.json"
    elif [[ -f "$palettes_file" && -f "$OHMYPOSH_DIR/$base_src" ]] && command -v jq &>/dev/null; then
        local key="${SCHEME}-${MODE}"
        if jq -e --arg k "$key" '.[$k] != null' "$palettes_file" >/dev/null 2>&1; then
            jq --slurpfile p "$palettes_file" --arg k "$key" '.palette = ($p[0][$k])' \
                "$OHMYPOSH_DIR/$base_src" > "$THEME_CACHE_DIR/ohmyposh.omp.json"
            echo "  ✓ ohmyposh.omp.json ← $base_src (palette: $key)"
        else
            cp "$OHMYPOSH_DIR/$base_src" "$THEME_CACHE_DIR/ohmyposh.omp.json"
            echo "  ✓ ohmyposh.omp.json ← $base_src"
        fi
    elif [[ -f "$OHMYPOSH_DIR/$base_src" ]]; then
        cp "$OHMYPOSH_DIR/$base_src" "$THEME_CACHE_DIR/ohmyposh.omp.json"
        echo "  ✓ ohmyposh.omp.json ← $base_src"
    else
        echo "  ✗ ohmyposh.omp.json — no matching file found"
    fi
}

sync_fish() {
    echo "Fish:"
    ensure_cache_dir
    local src="${MODE}.fish"
    if [[ -f "$FISH_DIR/themes/${SCHEME}-${MODE}.fish" ]]; then
        src="${SCHEME}-${MODE}.fish"
    elif [[ "$MODE" == "light" && "$SCHEME" == "catppuccin" && -f "$FISH_DIR/themes/catppuccin_latte.fish" ]]; then
        src="catppuccin_latte.fish"
    elif [[ "$MODE" == "dark" && "$SCHEME" == "catppuccin" && -f "$FISH_DIR/themes/catppuccin_mocha.fish" ]]; then
        src="catppuccin_mocha.fish"
    fi
    if [[ -f "$FISH_DIR/themes/$src" ]]; then
        cp "$FISH_DIR/themes/$src" "$THEME_CACHE_DIR/fish-theme.fish"
        if [[ -d "${XDG_CONFIG_HOME:-$HOME/.config}/fish" ]] && command -v fish &>/dev/null; then
            sed 's/^set -g /set -U /' "$FISH_DIR/themes/$src" | fish 2>/dev/null || true
        fi
        echo "  ✓ fish-theme.fish ← themes/$src"
    else
        echo "  ✗ fish-theme.fish — no matching file found"
    fi
}

sync_gtk() {
    echo "GTK3 / GTK4 (Libadwaita):"
    ensure_cache_dir

    local palettes_file="$OHMYPOSH_DIR/palettes.json"
    local p_key="${SCHEME}-${MODE}"
    local base mantle crust surface0 surface1 text subtext0 blue green yellow red mauve
    if [[ "$MODE" == "light" ]]; then
        base="#ffffff"; mantle="#f0f2f6"; crust="#e2e6ee"
        surface0="#d0d5e0"; surface1="#bcc3d0"
        text="#18181b"; subtext0="#3f3f46"
        blue="#0052a8"; green="#006428"; yellow="#755100"; red="#b32418"; mauve="#623896"
    else
        base="#1a1b26"; mantle="#24283b"; crust="#14151e"
        surface0="#2a2c3e"; surface1="#363b54"
        text="#c0caf5"; subtext0="#8d96b8"
        blue="#7aa2f7"; green="#9ece6a"; yellow="#e0af68"; red="#f7768e"; mauve="#bb9af7"
    fi

    if [[ -f "$palettes_file" ]] && command -v jq &>/dev/null; then
        local lookup="$p_key"
        jq -e --arg k "$lookup" '.[$k] != null' "$palettes_file" >/dev/null 2>&1 || lookup="default-${MODE}"
        jq -e --arg k "$lookup" '.[$k] != null' "$palettes_file" >/dev/null 2>&1 || lookup="glassmorphism-${MODE}"
        if jq -e --arg k "$lookup" '.[$k] != null' "$palettes_file" >/dev/null 2>&1; then
            local pvals
            pvals="$(jq -r --arg k "$lookup" '.[$k] | [.base, .mantle, .crust, .surface0, .surface1, .text, .subtext0, .blue, .green, .yellow, .red, .mauve] | @tsv' "$palettes_file" 2>/dev/null || true)"
            if [[ -n "$pvals" ]]; then
                IFS=$'\t' read -r base mantle crust surface0 surface1 text subtext0 blue green yellow red mauve <<< "$pvals"
            fi
        fi
    fi

    local accent_fg="$base"
    local prefer_dark=1
    local shade="rgba(0, 0, 0, 0.36)"
    local border_col="rgba(255, 255, 255, 0.10)"
    if [[ "$MODE" == "light" ]]; then
        accent_fg="#ffffff"
        prefer_dark=0
        shade="rgba(0, 0, 0, 0.08)"
        border_col="rgba(0, 0, 0, 0.12)"
    fi

    local gtk3_cache="$THEME_CACHE_DIR/gtk-3.0.css"
    local gtk4_cache="$THEME_CACHE_DIR/gtk-4.0.css"

    cat > "$gtk3_cache" <<EOF
/* Auto-generated by sync_theme.sh — ${SCHEME} (${MODE}) */
@define-color theme_bg_color ${base};
@define-color theme_fg_color ${text};
@define-color theme_base_color ${crust};
@define-color theme_text_color ${text};
@define-color theme_selected_bg_color ${blue};
@define-color theme_selected_fg_color ${accent_fg};
@define-color insensitive_bg_color ${mantle};
@define-color insensitive_fg_color ${subtext0};
@define-color borders ${border_col};
@define-color error_color ${red};
@define-color warning_color ${yellow};
@define-color success_color ${green};
@define-color accent_color ${blue};
@define-color accent_bg_color ${blue};
@define-color accent_fg_color ${accent_fg};

window,
.background {
    background-color: ${base};
    color: ${text};
}

headerbar {
    background-color: ${mantle};
    border-bottom: 1px solid ${border_col};
    color: ${text};
    padding: 4px 10px;
}

headerbar button:hover {
    background-color: ${surface0};
    border-color: ${blue};
    color: ${blue};
}

.sidebar,
placessidebar {
    background-color: ${mantle};
    border-right: 1px solid ${border_col};
    color: ${text};
}

.sidebar row:hover,
placessidebar row:hover {
    background-color: ${surface0};
}

.sidebar row:selected,
placessidebar row:selected {
    background-color: ${blue};
    color: ${accent_fg};
}

popover.background,
menu {
    background-color: ${mantle};
    border: 1px solid ${border_col};
    border-radius: 10px;
    color: ${text};
}

entry {
    background-color: ${surface0};
    border: 1px solid ${border_col};
    border-radius: 8px;
    color: ${text};
}

entry:focus {
    border-color: ${blue};
}

button.suggested-action {
    background-color: ${blue};
    color: ${accent_fg};
}

button.destructive-action {
    background-color: ${red};
    color: ${accent_fg};
}

scrollbar slider {
    background-color: ${surface1};
    border-radius: 4px;
    min-width: 6px;
    min-height: 6px;
}

scrollbar slider:hover {
    background-color: ${blue};
}
EOF

    cat > "$gtk4_cache" <<EOF
/* Auto-generated by sync_theme.sh — ${SCHEME} (${MODE}) */
@define-color accent_color ${blue};
@define-color accent_bg_color ${blue};
@define-color accent_fg_color ${accent_fg};
@define-color destructive_color ${red};
@define-color destructive_bg_color ${red};
@define-color destructive_fg_color ${accent_fg};
@define-color success_color ${green};
@define-color success_bg_color ${green};
@define-color success_fg_color ${accent_fg};
@define-color warning_color ${yellow};
@define-color warning_bg_color ${yellow};
@define-color warning_fg_color ${accent_fg};
@define-color error_color ${red};
@define-color error_bg_color ${red};
@define-color error_fg_color ${accent_fg};
@define-color window_bg_color ${base};
@define-color window_fg_color ${text};
@define-color view_bg_color ${crust};
@define-color view_fg_color ${text};
@define-color headerbar_bg_color ${mantle};
@define-color headerbar_fg_color ${text};
@define-color headerbar_border_color ${border_col};
@define-color headerbar_backdrop_color ${base};
@define-color headerbar_shade_color ${shade};
@define-color card_bg_color ${mantle};
@define-color card_fg_color ${text};
@define-color card_shade_color ${shade};
@define-color dialog_bg_color ${mantle};
@define-color dialog_fg_color ${text};
@define-color popover_bg_color ${mantle};
@define-color popover_fg_color ${text};
@define-color popover_shade_color ${shade};
@define-color sidebar_bg_color ${mantle};
@define-color sidebar_fg_color ${text};
@define-color sidebar_backdrop_color ${base};
@define-color sidebar_border_color ${border_col};
@define-color sidebar_shade_color ${shade};
@define-color shade_color ${shade};
@define-color scrollbar_outline_color ${surface1};
@define-color blue_1 ${blue};
@define-color purple_1 ${mauve};
EOF

    local cfg_home="${XDG_CONFIG_HOME:-$HOME/.config}"
    local gtk_theme icon_theme
    gtk_theme="$(resolve_gtk_theme "$MODE")"
    icon_theme="$(resolve_icon_theme "$SCHEME" "$MODE")"

    mkdir -p "$cfg_home/gtk-3.0" "$cfg_home/gtk-4.0" 2>/dev/null || true
    cp "$gtk3_cache" "$cfg_home/gtk-3.0/gtk.css"
    cp "$gtk4_cache" "$cfg_home/gtk-4.0/gtk.css"

    local ini
    for ini in "$cfg_home/gtk-3.0/settings.ini" "$cfg_home/gtk-4.0/settings.ini"; do
        _set_ini_key "$ini" "gtk-theme-name" "$gtk_theme"
        _set_ini_key "$ini" "gtk-icon-theme-name" "$icon_theme"
        _set_ini_key "$ini" "gtk-application-prefer-dark-theme" "$prefer_dark"
    done

    if [[ "$cfg_home" == "$HOME/.config" ]] && command -v gsettings &>/dev/null; then
        local color_scheme="prefer-dark"
        [[ "$MODE" == "light" ]] && color_scheme="prefer-light"
        gsettings set org.gnome.desktop.interface color-scheme "$color_scheme" 2>/dev/null || true
        gsettings set org.gnome.desktop.interface gtk-theme "$gtk_theme" 2>/dev/null || true
        if [[ -d "/usr/share/icons/${icon_theme}" || -d "${HOME}/.local/share/icons/${icon_theme}" ]]; then
            gsettings set org.gnome.desktop.interface icon-theme "$icon_theme" 2>/dev/null || true
        fi
    fi

    echo "  ✓ gtk-3.0.css & gtk-4.0.css ← palette: ${SCHEME}-${MODE} (theme: ${gtk_theme}, icons: ${icon_theme})"
}

init_cache_if_missing() {
    ensure_cache_dir
    [[ -s "$THEME_CACHE_DIR/swaync-style.css" ]]     || sync_swaync >/dev/null
    [[ -s "$THEME_CACHE_DIR/waybar-style.css" ]]     || sync_waybar >/dev/null
    [[ -s "$THEME_CACHE_DIR/rofi-colors.rasi" ]]     || sync_rofi >/dev/null
    [[ -s "$THEME_CACHE_DIR/kitty-theme.conf" ]]     || sync_kitty >/dev/null
    [[ -s "$THEME_CACHE_DIR/alacritty-theme.toml" ]] || sync_alacritty >/dev/null
    [[ -s "$THEME_CACHE_DIR/theme.lua" ]]            || sync_hyprland >/dev/null
    [[ -s "$THEME_CACHE_DIR/hyprlock-colors.conf" ]] || sync_hyprlock >/dev/null
    [[ -s "$THEME_CACHE_DIR/ohmyposh.omp.json" ]]    || sync_ohmyposh >/dev/null
    [[ -s "$THEME_CACHE_DIR/fish-theme.fish" ]]      || sync_fish >/dev/null
    [[ -s "$THEME_CACHE_DIR/gtk-4.0.css" && -s "$THEME_CACHE_DIR/gtk-3.0.css" ]] || sync_gtk >/dev/null
}

# ── Validate: check that all color files exist for current scheme ──
do_validate() {
    echo "Validating color files for scheme=${SCHEME} mode=${MODE}:"
    local errors=0

    local components=(
        "$SWAYNC_DIR:colors:css"
        "$WAYBAR_DIR:colors:css"
        "$ROFI_DIR:colors:rasi"
    )

    for entry in "${components[@]}"; do
        IFS=':' read -r dir prefix ext <<< "$entry"
        local name
        name=$(basename "$dir")
        local src
        src=$(resolve_file "$dir" "$prefix" "$ext")
        if [[ -n "$src" ]]; then
            echo "  ✓ $name: $src"
        else
            echo "  ✗ $name: MISSING ${prefix}-${SCHEME}-${MODE}.${ext} (and no fallback)"
            ((errors++)) || true
        fi
    done

    if [[ $errors -eq 0 ]]; then
        echo "All color files present."
    else
        echo "$errors missing file(s)."
        return 1
    fi
}

# ── Status ────────────────────────────────────────────────────
do_status() {
    echo "Current theme state:"
    echo "  Scheme : $SCHEME"
    echo "  Mode   : $MODE"
    echo "  Cache  : $THEME_CACHE_DIR"
    echo ""
    local f
    for f in theme.lua hyprlock-colors.conf rofi-colors.rasi waybar-style.css swaync-style.css kitty-theme.conf alacritty-theme.toml ohmyposh.omp.json fish-theme.fish gtk-3.0.css gtk-4.0.css; do
        if [[ -f "$THEME_CACHE_DIR/$f" ]]; then
            echo "  ✓ $f"
        else
            echo "  - $f (using repo default)"
        fi
    done
}

# ── All components ────────────────────────────────────────────
sync_all() {
    echo "Syncing all components to: ${SCHEME} (${MODE})"
    echo "────────────────────────────────────────────"
    sync_swaync
    sync_waybar
    sync_rofi
    sync_kitty
    sync_alacritty
    sync_hyprland
    sync_hyprlock
    sync_ohmyposh
    sync_fish
    sync_gtk
    echo "────────────────────────────────────────────"
    echo "✓ Theme sync complete"
}

# ── Main ──────────────────────────────────────────────────────
COMPONENT=""
case "${1:-}" in
    --init)
        init_cache_if_missing
        exit 0
        ;;
    --status)
        do_status
        exit 0
        ;;
    --validate)
        do_validate
        exit $?
        ;;
    --icon-theme)
        resolve_icon_theme "${2:-$SCHEME}" "${3:-$MODE}"
        exit 0
        ;;
    --gtk-theme)
        resolve_gtk_theme "${2:-$MODE}"
        exit 0
        ;;
    --component)
        COMPONENT="${2:-}"
        if [[ -z "$COMPONENT" ]]; then
            echo "Usage: $(basename "$0") --component <name>" >&2
            exit 1
        fi
        echo "Syncing $COMPONENT to: ${SCHEME} (${MODE})"
        echo "────────────────────────────────────────────"
        case "$COMPONENT" in
            swaync)     sync_swaync ;;
            waybar)     sync_waybar ;;
            rofi)       sync_rofi ;;
            kitty)      sync_kitty ;;
            alacritty)  sync_alacritty ;;
            hyprland)   sync_hyprland ;;
            hyprlock)   sync_hyprlock ;;
            ohmyposh)   sync_ohmyposh ;;
            fish)       sync_fish ;;
            gtk)        sync_gtk ;;
            *)
                echo "Unknown component: $COMPONENT" >&2
                echo "Available: swaync, waybar, rofi, kitty, alacritty, hyprland, hyprlock, ohmyposh, fish, gtk" >&2
                exit 1
                ;;
        esac
        echo "────────────────────────────────────────────"
        echo "✓ Done"
        ;;
    --swaync|--waybar|--rofi|--kitty|--alacritty|--hyprland|--hyprlock|--ohmyposh|--fish|--gtk)
        COMPONENT="${1#--}"
        echo "Syncing $COMPONENT to: ${SCHEME} (${MODE})"
        echo "────────────────────────────────────────────"
        "sync_${COMPONENT}"
        echo "────────────────────────────────────────────"
        echo "✓ Done"
        ;;
    ""|--all)
        sync_all
        ;;
    *)
        echo "Usage: $(basename "$0") [--init|--status|--validate|--component <name>|--<component>|--all]" >&2
        exit 1
        ;;
esac

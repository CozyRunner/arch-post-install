#!/usr/bin/env bash
# ╔══════════════════════════════════════════════════════════════╗
# ║                 Waybar Mode Switcher                         ║
# ║   Switch between Minimal Mode (essential) and Pro Mode (full)║
# ╚══════════════════════════════════════════════════════════════╝
#
# Usage:
#   waybar_mode.sh toggle       Switch between pro and minimal (default)
#   waybar_mode.sh minimal      Activate slim Minimal Mode bar
#   waybar_mode.sh pro          Activate full Pro Mode bar
#   waybar_mode.sh menu         Open interactive Rofi selector
#   waybar_mode.sh status       Print current mode (minimal | pro)
#   waybar_mode.sh config-path  Print active Waybar config file path
#   waybar_mode.sh launch       Exec Waybar with active mode config & theme CSS
#   waybar_mode.sh -h|--help    Show usage

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DOTFILES="$(cd "$SCRIPT_DIR/../.." 2>/dev/null && pwd || true)"
CACHE_ROOT="${XDG_CACHE_HOME:-$HOME/.cache}"
MODE_FILE="${CACHE_ROOT}/waybar_mode"
THEME_CACHE_DIR="${THEME_CACHE_DIR:-${CACHE_ROOT}/arch-theme}"

_resolve_dir() {
    local primary="$1" fallback="$2"
    if [[ -d "$primary" ]]; then
        echo "$primary"
    elif [[ -n "$fallback" && -d "$fallback" ]]; then
        echo "$fallback"
    else
        echo "$primary"
    fi
}

WAYBAR_DIR="$(_resolve_dir "${XDG_CONFIG_HOME:-$HOME/.config}/waybar" "${REPO_DOTFILES}/waybar")"
HYPR_SCRIPTS_DIR="$(_resolve_dir "${XDG_CONFIG_HOME:-$HOME/.config}/hypr/scripts" "${REPO_DOTFILES}/hypr/scripts")"
ROFI_THEME="${ROFI_THEME:-${XDG_CONFIG_HOME:-$HOME/.config}/rofi/floating-menu.rasi}"
if [[ ! -f "$ROFI_THEME" && -f "${REPO_DOTFILES}/rofi/floating-menu.rasi" ]]; then
    ROFI_THEME="${REPO_DOTFILES}/rofi/floating-menu.rasi"
fi

get_mode() {
    local mode="pro"
    if [[ -f "$MODE_FILE" ]]; then
        mode="$(tr -d '[:space:]' < "$MODE_FILE" 2>/dev/null || echo "pro")"
    fi
    case "$mode" in
        minimal|pro) echo "$mode" ;;
        *)           echo "pro" ;;
    esac
}

config_for_mode() {
    local mode="$1"
    if [[ "$mode" == "minimal" && -f "${WAYBAR_DIR}/config-minimal.jsonc" ]]; then
        echo "${WAYBAR_DIR}/config-minimal.jsonc"
    else
        echo "${WAYBAR_DIR}/config.jsonc"
    fi
}

has_wayland_session() {
    if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        return 0
    fi
    local sock="" candidate
    for candidate in "/run/user/$(id -u)"/wayland-*; do
        [[ -e "$candidate" && "$candidate" != *.lock ]] || continue
        sock="$candidate"
        break
    done
    if [[ -n "$sock" ]]; then
        WAYLAND_DISPLAY="$(basename "$sock")"
        export WAYLAND_DISPLAY
        return 0
    fi
    return 1
}

notify_mode() {
    local mode="$1"
    if command -v notify-send &>/dev/null && has_wayland_session; then
        local label="Pro Mode (full info)"
        [[ "$mode" == "minimal" ]] && label="Minimal Mode (essential)"
        notify-send "Waybar Mode" "Switched to ${label}" -i preferences-desktop-display -u low -t 2000 2>/dev/null || true
    fi
}

restart_waybar() {
    local mode="$1"
    local cfg style
    cfg="$(config_for_mode "$mode")"
    style="${THEME_CACHE_DIR}/waybar-style.css"

    if ! command -v waybar &>/dev/null; then
        return 0
    fi
    if ! has_wayland_session; then
        return 0
    fi

    pkill -x waybar 2>/dev/null || true
    local _w
    for _w in 1 2 3 4 5 6; do
        pgrep -x waybar >/dev/null 2>&1 || break
        sleep 0.05
    done

    local -a args=(-c "$cfg")
    [[ -s "$style" ]] && args+=(-s "$style")

    if command -v setsid &>/dev/null; then
        setsid -f waybar "${args[@]}" >/dev/null 2>&1 </dev/null || true
    else
        nohup waybar "${args[@]}" >/dev/null 2>&1 </dev/null &
    fi
}

set_mode() {
    local target="$1"
    case "$target" in
        minimal|pro) ;;
        *)
            echo "Error: invalid Waybar mode '${target}' (expected: minimal, pro)" >&2
            return 1
            ;;
    esac

    mkdir -p "$CACHE_ROOT" 2>/dev/null || true
    printf '%s\n' "$target" > "$MODE_FILE"

    if [[ -f "${HYPR_SCRIPTS_DIR}/sync_theme.sh" ]]; then
        WAYBAR_DIR="$WAYBAR_DIR" THEME_CACHE_DIR="$THEME_CACHE_DIR" \
            bash "${HYPR_SCRIPTS_DIR}/sync_theme.sh" --waybar >/dev/null 2>&1 || true
    fi

    restart_waybar "$target"
    notify_mode "$target"
    echo "Waybar mode set to: ${target}"
}

launch_waybar() {
    local mode cfg style
    mode="$(get_mode)"
    cfg="$(config_for_mode "$mode")"
    style="${THEME_CACHE_DIR}/waybar-style.css"

    if [[ -f "${HYPR_SCRIPTS_DIR}/sync_theme.sh" && ! -s "$style" ]]; then
        THEME_CACHE_DIR="$THEME_CACHE_DIR" \
            bash "${HYPR_SCRIPTS_DIR}/sync_theme.sh" --waybar >/dev/null 2>&1 || true
    fi

    local -a args=(-c "$cfg")
    [[ -s "$style" ]] && args+=(-s "$style")
    exec waybar "${args[@]}"
}

show_menu() {
    local cur options choice
    cur="$(get_mode)"
    options="󰍹  Pro Mode — Full system info & utilities
󰕮  Minimal Mode — Slim essential bar"

    local -a color_args=()
    local cache_colors="${THEME_CACHE_DIR}/rofi-colors.rasi"
    [[ -s "$cache_colors" ]] && color_args=(-theme-str "$(cat "$cache_colors")")

    choice=$(printf '%b\n' "$options" | rofi -dmenu -i \
        -p "󰍜 Waybar Mode" \
        -mesg "  Active: ${cur} (right-click Arch icon to toggle)" \
        -theme "$ROFI_THEME" \
        "${color_args[@]}") || true

    case "$choice" in
        *"Pro Mode"*)     set_mode "pro" ;;
        *"Minimal Mode"*) set_mode "minimal" ;;
    esac
}

usage() {
    cat <<'EOF'
Usage: waybar_mode.sh [COMMAND]

Commands:
  toggle       Toggle between pro and minimal mode [default]
  minimal      Switch to slim Minimal Mode (essential modules only)
  pro          Switch to full Pro Mode (current default layout)
  menu         Open interactive Rofi mode selector
  status       Print active mode (minimal | pro)
  config-path  Print active Waybar config path
  launch       Exec Waybar with active mode config and themed stylesheet
  -h, --help   Show this help message
EOF
}

main() {
    case "${1:-toggle}" in
        minimal)     set_mode "minimal" ;;
        pro)         set_mode "pro" ;;
        toggle)
            if [[ "$(get_mode)" == "minimal" ]]; then
                set_mode "pro"
            else
                set_mode "minimal"
            fi
            ;;
        menu)        show_menu ;;
        status)      get_mode ;;
        config-path) config_for_mode "$(get_mode)" ;;
        launch)      launch_waybar ;;
        -h|--help)   usage ;;
        *)           usage >&2; exit 1 ;;
    esac
}

main "$@"

#!/usr/bin/env bash
# ╔══════════════════════════════════════════════════════════════╗
# ║               Power Profile Switcher (Hyprland)              ║
# ║     Switch & Inspect power-profiles-daemon via Rofi/Waybar   ║
# ╚══════════════════════════════════════════════════════════════╝
#
# Usage:
#   power_profile.sh [menu]     Open interactive Rofi profile selector (default)
#   power_profile.sh cycle      Cycle performance -> balanced -> power-saver
#   power_profile.sh set <name> Apply a specific power profile
#   power_profile.sh status     Emit Waybar-compatible JSON status
#   power_profile.sh -h|--help  Show usage

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROFI_THEME="${ROFI_THEME:-$HOME/.config/rofi/floating-menu.rasi}"
if [[ ! -f "$ROFI_THEME" ]]; then
    REPO_THEME="$(cd "$SCRIPT_DIR/../../rofi" 2>/dev/null && pwd)/floating-menu.rasi"
    [[ -f "$REPO_THEME" ]] && ROFI_THEME="$REPO_THEME"
fi

notify() {
    local title="$1" body="$2" icon="${3:-battery-good-symbolic}"
    if command -v notify-send &>/dev/null; then
        notify-send "$title" "$body" -i "$icon" -u low -t 2500 2>/dev/null || true
    fi
}

usage() {
    cat <<'EOF'
Usage: power_profile.sh [COMMAND]

Commands:
  menu          Open interactive Rofi selector [default]
  cycle         Cycle through available power profiles
  set <profile> Set profile (performance | balanced | power-saver)
  status        Print Waybar-compatible JSON output
  -h, --help    Show this help message
EOF
}

require_ppd() {
    if ! command -v powerprofilesctl &>/dev/null; then
        notify "Power Profiles" "powerprofilesctl not found.\nInstall: sudo pacman -S power-profiles-daemon" "dialog-warning-symbolic"
        echo "Error: powerprofilesctl not found (install power-profiles-daemon)." >&2
        return 1
    fi
}

current_profile() {
    powerprofilesctl get 2>/dev/null || echo "balanced"
}

emit_status() {
    if ! command -v powerprofilesctl &>/dev/null; then
        printf '{"text":"󰾅","alt":"unavailable","tooltip":"power-profiles-daemon not installed","class":"unavailable"}\n'
        return 0
    fi
    local cur icon="󰾅"
    cur="$(current_profile)"
    case "$cur" in
        performance) icon="󰓅" ;;
        power-saver) icon="󰌪" ;;
        *)           icon="󰾅" ;;
    esac
    printf '{"text":"%s","alt":"%s","tooltip":"Power Profile: %s","class":"%s"}\n' \
        "$icon" "$cur" "$cur" "$cur"
}

set_profile() {
    local target="${1:-}"
    require_ppd || return 1
    case "$target" in
        performance|balanced|power-saver)
            powerprofilesctl set "$target"
            notify "Power Profile" "Switched to: ${target}"
            ;;
        *)
            echo "Invalid profile '${target}' (expected: performance, balanced, power-saver)" >&2
            return 1
            ;;
    esac
}

cycle_profile() {
    require_ppd || return 1
    local cur next="balanced"
    cur="$(current_profile)"
    case "$cur" in
        power-saver) next="balanced" ;;
        balanced)    next="performance" ;;
        performance) next="power-saver" ;;
    esac
    set_profile "$next"
}

show_menu() {
    require_ppd || return 1
    local cur
    cur="$(current_profile)"

    local options="󰓅  Performance
󰾅  Balanced
󰌪  Power Saver"

    local -a color_args=()
    local cache_colors="${XDG_CACHE_HOME:-$HOME/.cache}/arch-theme/rofi-colors.rasi"
    [[ -s "$cache_colors" ]] && color_args=(-theme-str "$(cat "$cache_colors")")

    local choice=""
    choice=$(echo -e "$options" | rofi -dmenu -i \
        -p "󰾅  Power" \
        -mesg "  Active: ${cur}" \
        -theme "$ROFI_THEME" \
        "${color_args[@]}") || true

    [[ -z "$choice" ]] && return 0

    case "$choice" in
        *"Performance"*) set_profile "performance" ;;
        *"Balanced"*)    set_profile "balanced" ;;
        *"Power Saver"*) set_profile "power-saver" ;;
    esac
}

main() {
    case "${1:-menu}" in
        menu)        show_menu ;;
        cycle)       cycle_profile ;;
        set)         shift; set_profile "${1:-}" ;;
        status)      emit_status ;;
        -h|--help)   usage ;;
        *)           usage >&2; exit 1 ;;
    esac
}

main "$@"

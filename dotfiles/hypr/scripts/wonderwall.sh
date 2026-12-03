#!/usr/bin/env bash
# ╔══════════════════════════════════════════════════════════════╗
# ║         WonderWall Manager & Hyprpaper Integration           ║
# ║   Browse/Download 4K Wallpapers · Sync & Apply to Hyprland   ║
# ╚══════════════════════════════════════════════════════════════╝
#
# Usage:
#   wonderwall.sh [open]          Launch or focus WonderWall GUI (default)
#   wonderwall.sh apply <path>    Apply a specific image via hyprpaper (v0.8+)
#   wonderwall.sh apply-latest    Apply newest downloaded WonderWall wallpaper
#   wonderwall.sh sync            Alias for apply-latest
#   wonderwall.sh ensure-conf     Seed runtime hyprpaper state file if missing
#   wonderwall.sh menu            Open interactive Rofi wallpaper menu
#   wonderwall.sh -h|--help       Show usage information

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HYPR_DIR="${HYPR_DIR:-$HOME/.config/hypr}"
HYPRPAPER_STATE_FILE="${HYPRPAPER_STATE_FILE:-$HOME/.cache/hypr/hyprpaper-state.conf}"
DEFAULT_WALLPAPER="${DEFAULT_WALLPAPER:-$HYPR_DIR/assets/Arch-Dark.png}"

ROFI_THEME="${ROFI_THEME:-$HOME/.config/rofi/floating-menu.rasi}"
if [[ ! -f "$ROFI_THEME" ]]; then
    REPO_THEME="$(cd "$SCRIPT_DIR/../../rofi" 2>/dev/null && pwd)/floating-menu.rasi"
    [[ -f "$REPO_THEME" ]] && ROFI_THEME="$REPO_THEME"
fi

# Candidate directories where WonderWall / user wallpapers may be downloaded
# Note: excludes ~/.local/share/ktechpit/WonderWall root to avoid UI cache/thumbnails.
WONDERWALL_DIRS=(
    "$HOME/.local/share/ktechpit/WonderWall/download"
    "$HOME/.var/app/com.ktechpit.wonderwall/data/ktechpit/WonderWall/download"
    "$HOME/Pictures/WonderWall"
    "$HOME/Pictures/Wallpapers"
    "$HOME/Pictures/wallpapers"
)

notify() {
    local title="$1"
    local body="$2"
    local icon="${3:-preferences-desktop-wallpaper-symbolic}"
    if command -v notify-send &>/dev/null; then
        notify-send "$title" "$body" -i "$icon" 2>/dev/null || true
    fi
}

usage() {
    cat <<'EOF'
Usage: wonderwall.sh [COMMAND] [ARGS]

Commands:
  open, launch      Launch WonderWall (or focus window if already open) [default]
  apply <path>      Apply a specific wallpaper via hyprpaper v0.8+ & persist state
  apply-latest      Apply the most recently downloaded wallpaper via hyprpaper
  sync              Alias for apply-latest
  ensure-conf       Seed ~/.cache/hypr/hyprpaper-state.conf if missing
  menu              Interactive Rofi menu for WonderWall & local wallpapers
  -h, --help        Show this help message
EOF
}

ensure_dirs() {
    mkdir -p "$HOME/Pictures/Wallpapers" 2>/dev/null || true
    mkdir -p "$HOME/.config/ktechpit" 2>/dev/null || true
}

write_state_conf() {
    local image_path="$1"
    local state_dir
    state_dir="$(dirname "$HYPRPAPER_STATE_FILE")"
    mkdir -p "$state_dir" 2>/dev/null || true

    cat >"$HYPRPAPER_STATE_FILE" <<EOF
wallpaper {
    monitor = 
    path = $image_path
    fit_mode = cover
}
EOF
}

ensure_conf() {
    if [[ ! -s "$HYPRPAPER_STATE_FILE" ]]; then
        local fallback="$DEFAULT_WALLPAPER"
        if [[ ! -f "$fallback" ]]; then
            fallback="$(cd "$SCRIPT_DIR/.." 2>/dev/null && pwd)/assets/Arch-Dark.png"
        fi
        write_state_conf "$fallback"
    fi
}

ensure_hyprpaper_running() {
    if command -v hyprpaper &>/dev/null && ! pgrep -x hyprpaper >/dev/null 2>&1; then
        ensure_conf
        nohup hyprpaper >/dev/null 2>&1 &
        disown || true
        sleep 0.3
    fi
}

apply_wallpaper() {
    local image_path="${1:-}"
    if [[ -z "$image_path" || ! -f "$image_path" ]]; then
        notify "WonderWall" "Wallpaper file not found: ${image_path:-empty}" "dialog-warning-symbolic"
        echo "Wallpaper file not found: ${image_path:-empty}" >&2
        return 1
    fi

    write_state_conf "$image_path"

    if command -v hyprctl &>/dev/null; then
        ensure_hyprpaper_running
        # hyprpaper v0.8+ uses `wallpaper` / `reload` (`preload` was removed in 0.8)
        hyprctl hyprpaper wallpaper ",${image_path},cover" 2>/dev/null || \
            hyprctl hyprpaper reload ",${image_path}" 2>/dev/null || true
    fi

    notify "Wallpaper Applied" "$(basename "$image_path")"
}

apply_latest_download() {
    local -a existing_dirs=()
    local dir
    for dir in "${WONDERWALL_DIRS[@]}"; do
        [[ -d "$dir" ]] && existing_dirs+=("$dir")
    done

    local latest_file=""
    if [[ ${#existing_dirs[@]} -gt 0 ]]; then
        latest_file=$(find "${existing_dirs[@]}" -type f \
            \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \) \
            -printf '%T@\t%p\0' 2>/dev/null \
            | sort -znr \
            | head -z -n 1 \
            | tr -d '\0' \
            | cut -f2- || true)
    fi

    if [[ -z "$latest_file" ]]; then
        notify "WonderWall" "No downloaded wallpapers found.\nDownload one in WonderWall first." "dialog-warning-symbolic"
        echo "No downloaded wallpapers found." >&2
        return 1
    fi

    apply_wallpaper "$latest_file"
}

launch_wonderwall() {
    if ! command -v wonderwall &>/dev/null; then
        notify "WonderWall" "WonderWall is not installed.\nInstall via: yay -S wonderwall" "dialog-warning-symbolic"
        echo "[WARN] wonderwall is not installed. Install via: yay -S wonderwall" >&2
        return 1
    fi

    ensure_dirs

    # Focus existing WonderWall window if already open under Hyprland
    if command -v hyprctl &>/dev/null && command -v jq &>/dev/null; then
        local existing_addr=""
        existing_addr=$(hyprctl clients -j 2>/dev/null | jq -r '.[] | select(.class | test("wonderwall"; "i")) | .address' | head -n 1 || true)
        if [[ -n "$existing_addr" && "$existing_addr" != "null" ]]; then
            hyprctl dispatch focuswindow "address:$existing_addr" 2>/dev/null || true
            return 0
        fi
    fi

    # Launch detached from caller shell; Qt6 uses QT_QPA_PLATFORM from env.lua
    nohup wonderwall >/dev/null 2>&1 &
    disown || true
}

show_menu() {
    local options="󰖟  Open WonderWall (Browse & Download)
󰋩  Pick Local / Downloaded Wallpaper
󰸉  Apply Latest WonderWall Download"

    local -a color_args=()
    local cache_colors="${XDG_CACHE_HOME:-$HOME/.cache}/arch-theme/rofi-colors.rasi"
    [[ -s "$cache_colors" ]] && color_args=(-theme-str "$(cat "$cache_colors")")

    local choice=""
    choice=$(echo -e "$options" | rofi -dmenu -i \
        -p "󰋩  Wallpapers" \
        -mesg "  WonderWall & Hyprpaper" \
        -theme "$ROFI_THEME" \
        "${color_args[@]}") || true

    [[ -z "$choice" ]] && return 0

    case "$choice" in
        *"Open WonderWall"*)
            launch_wonderwall
            ;;
        *"Pick Local"*)
            bash "$SCRIPT_DIR/wallpaper_picker.sh"
            ;;
        *"Apply Latest"*)
            apply_latest_download
            ;;
    esac
}

main() {
    case "${1:-open}" in
        open|launch)
            launch_wonderwall
            ;;
        apply)
            shift
            apply_wallpaper "${1:-}"
            ;;
        apply-latest|sync)
            apply_latest_download
            ;;
        ensure-conf)
            ensure_conf
            ;;
        menu)
            show_menu
            ;;
        -h|--help|help)
            usage
            ;;
        *)
            usage >&2
            exit 1
            ;;
    esac
}

main "$@"

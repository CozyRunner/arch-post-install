#!/usr/bin/env bash
# ╔══════════════════════════════════════════════════════════════╗
# ║         WonderWall Manager & Hyprpaper Integration           ║
# ║   Browse/Download 4K Wallpapers · Sync & Apply to Hyprland   ║
# ╚══════════════════════════════════════════════════════════════╝
#
# Usage:
#   wonderwall.sh [open]          Launch or focus WonderWall GUI (default)
#   wonderwall.sh apply-latest    Apply newest downloaded WonderWall wallpaper
#   wonderwall.sh sync            Alias for apply-latest
#   wonderwall.sh menu            Open interactive Rofi wallpaper menu
#   wonderwall.sh -h|--help       Show usage information

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HYPR_DIR="${HYPR_DIR:-$HOME/.config/hypr}"
ROFI_THEME="${ROFI_THEME:-$HOME/.config/rofi/floating-menu.rasi}"
if [[ ! -f "$ROFI_THEME" ]]; then
    REPO_THEME="$(cd "$SCRIPT_DIR/../../rofi" 2>/dev/null && pwd)/floating-menu.rasi"
    [[ -f "$REPO_THEME" ]] && ROFI_THEME="$REPO_THEME"
fi

# Candidate directories where WonderWall / user wallpapers may be downloaded
WONDERWALL_DIRS=(
    "$HOME/.local/share/ktechpit/WonderWall/download"
    "$HOME/.local/share/ktechpit/WonderWall"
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
Usage: wonderwall.sh [COMMAND]

Commands:
  open, launch      Launch WonderWall (or focus window if already open) [default]
  apply-latest      Apply the most recently downloaded wallpaper via hyprpaper
  sync              Alias for apply-latest
  menu              Interactive Rofi menu for WonderWall & local wallpapers
  -h, --help        Show this help message
EOF
}

ensure_dirs() {
    mkdir -p "$HOME/Pictures/Wallpapers" 2>/dev/null || true
    mkdir -p "$HOME/.config/ktechpit" 2>/dev/null || true
}

apply_wallpaper() {
    local image_path="$1"
    if [[ -z "$image_path" || ! -f "$image_path" ]]; then
        notify "WonderWall" "Wallpaper file not found: ${image_path:-empty}" "dialog-warning-symbolic"
        return 1
    fi

    if command -v hyprctl &>/dev/null; then
        hyprctl hyprpaper preload "$image_path" 2>/dev/null || true
        hyprctl hyprpaper wallpaper ",$image_path" 2>/dev/null || true
    fi

    # Persist wallpaper choice for hyprpaper across restarts
    mkdir -p "$HYPR_DIR" 2>/dev/null || true
    cat >"$HYPR_DIR/hyprpaper.conf" <<EOF
preload = $image_path

wallpaper {
    monitor = 
    path = $image_path
    fit_mode = cover
}
EOF

    notify "Wallpaper Applied" "$(basename "$image_path")"
}

apply_latest_download() {
    local latest_file=""
    local latest_mtime=0
    local dir file mtime

    for dir in "${WONDERWALL_DIRS[@]}"; do
        [[ -d "$dir" ]] || continue
        while IFS= read -r -d '' file; do
            mtime=$(stat -c '%Y' "$file" 2>/dev/null || echo 0)
            if (( mtime > latest_mtime )); then
                latest_mtime="$mtime"
                latest_file="$file"
            fi
        done < <(find "$dir" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \) -print0 2>/dev/null)
    done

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

    local choice=""
    choice=$(echo -e "$options" | rofi -dmenu -i \
        -p "󰋩  Wallpapers" \
        -mesg "  WonderWall & Hyprpaper" \
        -theme "$ROFI_THEME") || true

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
        apply-latest|sync)
            apply_latest_download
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

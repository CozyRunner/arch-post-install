#!/usr/bin/env bash
# Wallpaper Changer — Browse and set wallpaper with image previews
# Uses rofi's icon column to show thumbnail previews in a grid

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROFI_THEME="${ROFI_THEME:-$HOME/.config/rofi/wallpaper-picker.rasi}"
if [[ ! -f "$ROFI_THEME" ]]; then
    REPO_THEME="$(cd "$SCRIPT_DIR/../../rofi" 2>/dev/null && pwd)/wallpaper-picker.rasi"
    [[ -f "$REPO_THEME" ]] && ROFI_THEME="$REPO_THEME"
fi

WALLPAPER_DIRS=(
    "$HOME/Pictures/wallpapers"
    "$HOME/Pictures/Wallpapers"
    "$HOME/Pictures/WonderWall"
    "$HOME/.local/share/ktechpit/WonderWall/download"
    "$HOME/.var/app/com.ktechpit.wonderwall/data/ktechpit/WonderWall/download"
    "$HOME/.config/hypr/assets"
)

notify() {
    local title="$1"
    local body="$2"
    local icon="${3:-preferences-desktop-wallpaper-symbolic}"
    if command -v notify-send &>/dev/null; then
        notify-send "$title" "$body" -i "$icon" 2>/dev/null || true
    fi
}

# Collect all wallpaper files (deduplicated)
wallpapers=()
declare -A seen_files=()
for dir in "${WALLPAPER_DIRS[@]}"; do
    if [[ -d "$dir" ]]; then
        while IFS= read -r -d '' file; do
            if [[ -z "${seen_files[$file]:-}" ]]; then
                seen_files["$file"]=1
                wallpapers+=("$file")
            fi
        done < <(find "$dir" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \) -print0 | sort -z)
    fi
done

if [[ ${#wallpapers[@]} -eq 0 ]]; then
    notify "Wallpaper Changer" "No wallpapers found in:\n~/Pictures/wallpapers\n~/Pictures/Wallpapers\n~/.local/share/ktechpit/WonderWall/download\n~/.config/hypr/assets" "dialog-warning-symbolic"
    exit 1
fi

# Build rofi list with image icons using \0icon\x1f protocol
build_entries() {
    local wp name label
    for wp in "${wallpapers[@]}"; do
        name=$(basename "$wp")
        label="${name%.*}"
        echo -en "${label}\0icon\x1f${wp}\n"
    done
}

local_color_args=()
ROFI_CACHE_COLORS="${XDG_CACHE_HOME:-$HOME/.cache}/arch-theme/rofi-colors.rasi"
[[ -s "$ROFI_CACHE_COLORS" ]] && local_color_args=(-theme-str "$(cat "$ROFI_CACHE_COLORS")")

# Show picker in rofi and return 0-based index (-format i) to avoid basename collisions
selected_idx=""
selected_idx=$(build_entries | rofi -dmenu -i -format i \
    -p "󰋩  Wallpaper" \
    -theme "$ROFI_THEME" \
    "${local_color_args[@]}") || true

[[ -z "$selected_idx" ]] && exit 0
if [[ ! "$selected_idx" =~ ^[0-9]+$ ]] || (( selected_idx >= ${#wallpapers[@]} )); then
    exit 1
fi

selected_path="${wallpapers[$selected_idx]}"
[[ -z "$selected_path" || ! -f "$selected_path" ]] && exit 1

if [[ -x "$SCRIPT_DIR/wonderwall.sh" ]]; then
    exec "$SCRIPT_DIR/wonderwall.sh" apply "$selected_path"
fi

# Fallback if wonderwall.sh is unavailable
if command -v hyprctl &>/dev/null; then
    hyprctl hyprpaper wallpaper ",${selected_path},cover" 2>/dev/null || \
        hyprctl hyprpaper reload ",${selected_path}" 2>/dev/null || true
fi
notify "Wallpaper Changed" "$(basename "$selected_path")"

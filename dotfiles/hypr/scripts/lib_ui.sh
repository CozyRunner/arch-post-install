#!/usr/bin/env bash
# ──────────────────────────────────────────────────────────────────────────────
# Library: lib_ui.sh
# Description: Shared terminal launcher and themed Rofi dmenu helpers for
#              Hyprland and Waybar desktop scripts.
# ──────────────────────────────────────────────────────────────────────────────

# Launch a terminal command detached from the caller with consistent class/title flags.
# Usage: launch_term <title> <class> <command...>
launch_term() {
    local title="$1"
    local class="$2"
    shift 2

    local term_app="${TERMINAL:-kitty}"
    local term_bin
    term_bin="$(command -v "$term_app" 2>/dev/null || command -v kitty 2>/dev/null || command -v alacritty 2>/dev/null || echo "kitty")"

    if [[ "$term_bin" == *"alacritty"* ]]; then
        "$term_bin" --title "$title" --class "$class" -e "$@" & disown
    elif [[ "$term_bin" == *"foot"* ]]; then
        "$term_bin" --title "$title" --app-id "$class" "$@" & disown
    elif [[ "$term_bin" == *"ghostty"* ]]; then
        "$term_bin" --title="$title" --class="$class" -e "$@" & disown
    else
        "$term_bin" --title "$title" --class "$class" "$@" & disown
    fi
}

# Run rofi -dmenu reading entries from stdin with cached light/dark theme colors.
# Usage: echo -e "$opts" | rofi_dmenu_themed <prompt> <message> <theme_file> [extra_rofi_args...]
rofi_dmenu_themed() {
    local prompt="$1"
    local message="$2"
    local theme_file="${3:-}"
    shift 3 || true

    local -a cmd=(rofi -dmenu -i -p "$prompt")
    [[ -n "$message" ]] && cmd+=(-mesg "$message")
    [[ -n "$theme_file" && -f "$theme_file" ]] && cmd+=(-theme "$theme_file")

    local cache_colors="${XDG_CACHE_HOME:-$HOME/.cache}/arch-theme/rofi-colors.rasi"
    [[ -s "$cache_colors" ]] && cmd+=(-theme-str "$(cat "$cache_colors")")

    if [[ $# -gt 0 ]]; then
        cmd+=("$@")
    fi

    local choice=""
    choice="$("${cmd[@]}" 2>/dev/null)" || true
    printf '%s' "$choice"
}

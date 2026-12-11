#!/usr/bin/env bash
# ╔══════════════════════════════════════════════════════════════╗
# ║             Hyprland Manuals & Keybindings Viewer            ║
# ║          Powered by Rofi + Glow (Markdown Renderer)          ║
# ╚══════════════════════════════════════════════════════════════╝
#
# Usage:
#   manuals.sh [menu]             # Interactive Rofi manuals selector
#   manuals.sh keybindings        # Open Keybindings Reference in glow
#   manuals.sh user-manual        # Open Desktop User Manual in glow
#   manuals.sh theming            # Open Theming & Wallpapers Manual in glow
#   manuals.sh cli                # Open CLI Tools & Health Manual in glow
#   manuals.sh browse             # Browse all manuals in glow TUI
#   manuals.sh <path.md>          # Open arbitrary markdown file/directory
#   manuals.sh --list             # Print resolved manual paths

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ -z "${MANUALS_DIR:-}" ]]; then
    if [[ -d "${XDG_CONFIG_HOME:-$HOME/.config}/hypr/manuals" ]]; then
        MANUALS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/manuals"
    else
        MANUALS_DIR="$(cd "$SCRIPT_DIR/../manuals" 2>/dev/null && pwd || true)"
    fi
fi

REPO_ROOT="${REPO_ROOT:-$(cd "$SCRIPT_DIR/../../.." 2>/dev/null && pwd || true)}"
[[ -f "$REPO_ROOT/README.md" ]] || REPO_ROOT="$HOME/arch-post-install"

ROFI_THEME="${ROFI_THEME:-${XDG_CONFIG_HOME:-$HOME/.config}/rofi/floating-menu.rasi}"
if [[ ! -f "$ROFI_THEME" ]]; then
    REPO_ROFI_THEME="$(cd "$SCRIPT_DIR/../../rofi" 2>/dev/null && pwd || true)/floating-menu.rasi"
    [[ -f "$REPO_ROFI_THEME" ]] && ROFI_THEME="$REPO_ROFI_THEME"
fi

TERM_APP="${TERMINAL:-kitty}"

# shellcheck source=./lib_ui.sh
source "$SCRIPT_DIR/lib_ui.sh"

detect_glow_style() {
    local mode=""
    local mode_file="${XDG_CACHE_HOME:-$HOME/.cache}/theme_mode"
    if [[ -f "$mode_file" ]]; then
        mode="$(tr -d '[:space:]' < "$mode_file" 2>/dev/null || true)"
    elif command -v gsettings &>/dev/null; then
        local cs
        cs="$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null || true)"
        [[ "$cs" == *"prefer-light"* ]] && mode="light"
    fi
    if [[ "$mode" == "light" ]]; then
        echo "light"
    else
        echo "dark"
    fi
}

open_markdown() {
    local target="$1"
    local title="${2:-Manual Viewer}"

    if [[ ! -e "$target" ]]; then
        command -v notify-send &>/dev/null && \
            notify-send "Manuals" "Document not found: $target" -i dialog-warning 2>/dev/null || true
        echo "Document not found: $target" >&2
        return 1
    fi

    if ! command -v glow &>/dev/null; then
        if [[ -f "$target" ]] && command -v less &>/dev/null; then
            launch_term "$title" "large-floating-term" less -R "$target"
            return 0
        fi
        command -v notify-send &>/dev/null && \
            notify-send "Glow Not Installed" "Install glow with: sudo pacman -S glow" -i dialog-warning 2>/dev/null || true
        echo "glow not found. Install with: sudo pacman -S glow" >&2
        return 1
    fi

    local style
    style="$(detect_glow_style)"

    if [[ -d "$target" ]]; then
        launch_term "$title (Glow)" "large-floating-term" glow -t -s "$style" "$target"
    else
        launch_term "$title (Glow)" "large-floating-term" glow -p -s "$style" -w 100 "$target"
    fi
}

list_manuals() {
    echo "Manuals directory: ${MANUALS_DIR:-unset}"
    local f
    for f in keybindings.md user-manual.md theming-wallpapers.md cli-and-tui-guide.md; do
        if [[ -f "${MANUALS_DIR}/${f}" ]]; then
            echo "  ✓ ${MANUALS_DIR}/${f}"
        else
            echo "  ✗ ${MANUALS_DIR}/${f} (missing)"
        fi
    done
    if [[ -f "${REPO_ROOT}/README.md" ]]; then
        echo "  ✓ ${REPO_ROOT}/README.md"
    fi
    if [[ -f "${REPO_ROOT}/docs/KNOWLEDGE_BASE.md" ]]; then
        echo "  ✓ ${REPO_ROOT}/docs/KNOWLEDGE_BASE.md"
    fi
}

show_menu() {
    local options="󰌌  Keybindings Guide
󰋗  Desktop User Manual
󰏘  Theming & Wallpapers Guide
󰆍  CLI Tools & Health Manual
󰂺  Browse All Manuals (Glow TUI)"

    if [[ -f "${REPO_ROOT}/README.md" ]]; then
        options+=$'\n󰈙  Project README'
    fi
    if [[ -f "${REPO_ROOT}/docs/KNOWLEDGE_BASE.md" ]]; then
        options+=$'\n󰠮  System Knowledge Base'
    fi

    local choice=""
    choice=$(echo -e "$options" | rofi_dmenu_themed "󰂺 Manuals" "  Select a guide to render in Glow (j/k scroll · / search · q quit)" "$ROFI_THEME") || true

    [[ -z "$choice" ]] && exit 0

    case "$choice" in
        *"Keybindings"*)
            open_markdown "${MANUALS_DIR}/keybindings.md" "Keybindings Guide"
            ;;
        *"Desktop User Manual"*)
            open_markdown "${MANUALS_DIR}/user-manual.md" "Desktop User Manual"
            ;;
        *"Theming & Wallpapers"*)
            open_markdown "${MANUALS_DIR}/theming-wallpapers.md" "Theming & Wallpapers Guide"
            ;;
        *"CLI Tools"*)
            open_markdown "${MANUALS_DIR}/cli-and-tui-guide.md" "CLI Tools & Health Manual"
            ;;
        *"Browse All Manuals"*)
            open_markdown "${MANUALS_DIR}" "Desktop Manuals"
            ;;
        *"Project README"*)
            open_markdown "${REPO_ROOT}/README.md" "Project README"
            ;;
        *"Knowledge Base"*)
            open_markdown "${REPO_ROOT}/docs/KNOWLEDGE_BASE.md" "System Knowledge Base"
            ;;
    esac
}

show_help() {
    cat << EOF
Usage: $(basename "$0") [COMMAND|PATH]

Open Hyprland keybinding guides and user manuals rendered with glow.

Commands:
  menu            Open Rofi manuals menu (default)
  keybindings     Open Keybindings Reference
  user-manual     Open Desktop User Manual
  theming         Open Theming & Wallpapers Manual
  cli             Open CLI Tools & Health Manual
  browse          Open Glow TUI across manuals directory
  readme          Open repository README.md
  kb              Open repository docs/KNOWLEDGE_BASE.md
  --list          List available manual documents
  -h, --help      Show this help message
EOF
}

ACTION="${1:-menu}"
case "$ACTION" in
    menu)
        show_menu
        ;;
    keybindings|keys)
        open_markdown "${MANUALS_DIR}/keybindings.md" "Keybindings Guide"
        ;;
    user-manual|manual|guide)
        open_markdown "${MANUALS_DIR}/user-manual.md" "Desktop User Manual"
        ;;
    theming|theme|wallpapers)
        open_markdown "${MANUALS_DIR}/theming-wallpapers.md" "Theming & Wallpapers Guide"
        ;;
    cli|tui|tools)
        open_markdown "${MANUALS_DIR}/cli-and-tui-guide.md" "CLI Tools & Health Manual"
        ;;
    browse|all|tui-dir)
        open_markdown "${MANUALS_DIR}" "Desktop Manuals"
        ;;
    readme)
        open_markdown "${REPO_ROOT}/README.md" "Project README"
        ;;
    kb|knowledge-base)
        open_markdown "${REPO_ROOT}/docs/KNOWLEDGE_BASE.md" "System Knowledge Base"
        ;;
    --list|list)
        list_manuals
        ;;
    -h|--help)
        show_help
        ;;
    *)
        open_markdown "$ACTION" "$(basename "$ACTION")"
        ;;
esac

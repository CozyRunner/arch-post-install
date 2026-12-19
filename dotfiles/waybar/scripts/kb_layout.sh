#!/usr/bin/env bash
# Script to get current keyboard layout for Waybar

set -euo pipefail

LAYOUT=""
if command -v hyprctl &>/dev/null && command -v jq &>/dev/null; then
    LAYOUT=$(hyprctl devices -j 2>/dev/null | jq -r '.keyboards[] | select(.main == true) | .active_keymap' 2>/dev/null | head -n 1 || true)
fi
LAYOUT="${LAYOUT:-Unknown}"

case "$LAYOUT" in
    "English (US)")
        ICON=""
        TEXT="US"
        ;;
    "English (India, with rupee)")
        ICON=""
        TEXT="IN"
        ;;
    *)
        ICON=""
        TEXT="$LAYOUT"
        ;;
esac

if command -v jq &>/dev/null; then
    jq -nc --arg text "$ICON $TEXT" --arg tooltip "$LAYOUT" '{text: $text, tooltip: $tooltip}'
else
    esc_text="${TEXT//\\/\\\\}"; esc_text="${esc_text//\"/\\\"}"
    esc_layout="${LAYOUT//\\/\\\\}"; esc_layout="${esc_layout//\"/\\\"}"
    printf '{"text":"%s %s","tooltip":"%s"}\n' "$ICON" "$esc_text" "$esc_layout"
fi

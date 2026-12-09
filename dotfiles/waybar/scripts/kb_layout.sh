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

echo "{\"text\": \"$ICON $TEXT\", \"tooltip\": \"$LAYOUT\"}"

#!/usr/bin/env bash
# Waybar Power Menu wrapper — delegates to ~/.config/hypr/scripts/power_menu.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HYPR_POWER_MENU="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/scripts/power_menu.sh"
if [[ ! -f "$HYPR_POWER_MENU" ]]; then
    HYPR_POWER_MENU="$(cd "$SCRIPT_DIR/../../hypr/scripts" 2>/dev/null && pwd || true)/power_menu.sh"
fi

exec bash "$HYPR_POWER_MENU" "$@"

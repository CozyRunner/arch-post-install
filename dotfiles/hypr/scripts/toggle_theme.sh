#!/usr/bin/env bash
# ============================================================
# toggle_theme.sh — Glassmorphism "Lumina" Theme Switcher
# Usage:
#   toggle_theme.sh [light|dark|auto] [scheme]
#
# Scheme examples: glassmorphism catppuccin everforest gruvbox
#                  nord rose-pine tokyonight
# ============================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CACHE_ROOT="${XDG_CACHE_HOME:-$HOME/.cache}"
THEME_STATE="$CACHE_ROOT/theme_mode"
SCHEME_STATE="$CACHE_ROOT/theme_scheme"

# Helper: apply & persist wallpaper via wonderwall.sh (hyprpaper v0.8+ compatible)
apply_theme_wallpaper() {
    local img="$1"
    [[ -f "$img" ]] || return 0
    if [[ -x "$SCRIPT_DIR/wonderwall.sh" ]]; then
        "$SCRIPT_DIR/wonderwall.sh" apply "$img" >/dev/null 2>&1 || true
    elif command -v hyprctl &>/dev/null; then
        hyprctl hyprpaper wallpaper ",${img},cover" 2>/dev/null || \
            hyprctl hyprpaper reload ",${img}" 2>/dev/null || true
    fi
}

notify_theme() {
    local title="$1" body="$2" icon="$3"
    if command -v notify-send &>/dev/null; then
        notify-send "$title" "$body" -i "$icon" -u low -t 3000 2>/dev/null || true
    fi
}

# ── Read & persist state ──────────────────────────────────────
mkdir -p "$CACHE_ROOT" 2>/dev/null || true
SCHEME=$(cat "$SCHEME_STATE" 2>/dev/null || echo "glassmorphism")
CURRENT_SCHEME=$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null || echo "'prefer-dark'")

if [[ "$CURRENT_SCHEME" == "'prefer-dark'" ]]; then
    TARGET_MODE="light"
else
    TARGET_MODE="dark"
fi

if [[ "${1:-}" == "light" || "${1:-}" == "dark" ]]; then
    TARGET_MODE="$1"
fi

if [[ -n "${2:-}" ]]; then
    SCHEME="$2"
    echo "$SCHEME" > "$SCHEME_STATE"
fi

echo "🎨 Activating: ${SCHEME^} (${TARGET_MODE} mode)…"
echo "$TARGET_MODE" > "$THEME_STATE"

# ── Apply GTK / Kvantum / Wallpaper per mode ─────────────────
TARGET_ICON_THEME="$("$SCRIPT_DIR/sync_theme.sh" --icon-theme "$SCHEME" "$TARGET_MODE" 2>/dev/null || echo "")"
if [[ -z "$TARGET_ICON_THEME" ]]; then
    if [[ "$TARGET_MODE" == "light" ]]; then
        TARGET_ICON_THEME="Papirus-Light"
    else
        TARGET_ICON_THEME="Papirus-Dark"
    fi
fi

TARGET_GTK_THEME="$("$SCRIPT_DIR/sync_theme.sh" --gtk-theme "$TARGET_MODE" 2>/dev/null || echo "")"
if [[ -z "$TARGET_GTK_THEME" ]]; then
    if [[ "$TARGET_MODE" == "light" ]]; then
        TARGET_GTK_THEME="Adwaita"
    else
        TARGET_GTK_THEME="Adwaita-dark"
    fi
fi

if [[ "$TARGET_MODE" == "light" ]]; then
    gsettings set org.gnome.desktop.interface color-scheme 'prefer-light' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface gtk-theme "${TARGET_GTK_THEME}" 2>/dev/null || true
    if [[ -d "/usr/share/icons/${TARGET_ICON_THEME}" || -d "$HOME/.local/share/icons/${TARGET_ICON_THEME}" ]]; then
        gsettings set org.gnome.desktop.interface icon-theme "${TARGET_ICON_THEME}" 2>/dev/null || true
    fi
    gsettings set org.gnome.desktop.interface cursor-theme 'Bibata-Modern-Ice' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface cursor-size 24 2>/dev/null || true

    # Sync all out-of-tree UI component caches & reload compositors/bars
    "$SCRIPT_DIR/sync_theme.sh" --all >/dev/null

    if [[ -f "$HOME/.config/hypr/assets/${SCHEME}-light.jpg" ]]; then
        apply_theme_wallpaper "$HOME/.config/hypr/assets/${SCHEME}-light.jpg"
    elif [[ -f "$HOME/.config/hypr/assets/${SCHEME}-light.png" ]]; then
        apply_theme_wallpaper "$HOME/.config/hypr/assets/${SCHEME}-light.png"
    else
        apply_theme_wallpaper "$HOME/.config/hypr/assets/Arch-Light.png"
    fi

    notify_theme "🌅 Theme Activated" "Scheme: ${SCHEME^} · Light Mode" "weather-clear-symbolic"
else
    gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface gtk-theme "${TARGET_GTK_THEME}" 2>/dev/null || true
    if [[ -d "/usr/share/icons/${TARGET_ICON_THEME}" || -d "$HOME/.local/share/icons/${TARGET_ICON_THEME}" ]]; then
        gsettings set org.gnome.desktop.interface icon-theme "${TARGET_ICON_THEME}" 2>/dev/null || true
    fi
    gsettings set org.gnome.desktop.interface cursor-theme 'Bibata-Modern-Ice' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface cursor-size 24 2>/dev/null || true

    # Sync all out-of-tree UI component caches & reload compositors/bars
    "$SCRIPT_DIR/sync_theme.sh" --all >/dev/null

    if [[ -f "$HOME/.config/hypr/assets/${SCHEME}-dark.jpg" ]]; then
        apply_theme_wallpaper "$HOME/.config/hypr/assets/${SCHEME}-dark.jpg"
    elif [[ -f "$HOME/.config/hypr/assets/${SCHEME}-dark.png" ]]; then
        apply_theme_wallpaper "$HOME/.config/hypr/assets/${SCHEME}-dark.png"
    else
        apply_theme_wallpaper "$HOME/.config/hypr/assets/Arch-Dark.png"
    fi

    notify_theme "🌙 Theme Activated" "Scheme: ${SCHEME^} · Dark Mode" "weather-clear-night-symbolic"
fi

echo "✓ Theme switch complete: ${SCHEME} (${TARGET_MODE})"

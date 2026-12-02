#!/usr/bin/env bash
# ============================================================
# toggle_theme.sh — Glassmorphism "Lumina" Theme Switcher
# Usage:
#   toggle_theme.sh [light|dark|auto] [scheme]
#
# Scheme examples: glassmorphism catppuccin everforest gruvbox
#                  nord rose-pine tokyonight
#
# Examples:
#   toggle_theme.sh dark glassmorphism     ← Lumina Dark
#   toggle_theme.sh light glassmorphism    ← Lumina Light
#   toggle_theme.sh dark catppuccin        ← Original presets
#   toggle_theme.sh                        ← Auto-detect + last scheme
# ============================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ── Config paths ─────────────────────────────────────────────
THEME_DIR="$HOME/.config/hypr/themes/presets"
HYPR_THEME="$HOME/.config/hypr/theme.lua"
HYPR_THEME_CONF="$HOME/.config/hypr/theme.conf"
HYPRLOCK_DIR="$HOME/.config/hypr"
WAYBAR_CONFIG="$HOME/.config/waybar"
KITTY_CONFIG="$HOME/.config/kitty"
ROFI_CONFIG="$HOME/.config/rofi"
ALACRITTY_CONFIG="$HOME/.config/alacritty"
SWAYNC_CONFIG="$HOME/.config/swaync"
GTK3_CONFIG="$HOME/.config/gtk-3.0"
SUPERFILE_CONFIG="$HOME/.config/superfile"
THEME_STATE="$HOME/.cache/theme_mode"
SCHEME_STATE="$HOME/.cache/theme_scheme"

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

# Helper: reload Waybar/Kitty/Kvantum/GTK safely
notify_theme() {
  local title="$1" body="$2" icon="$3"
  if command -v notify-send &>/dev/null; then
    notify-send "$title" "$body" -i "$icon" -u low -t 3000 2>/dev/null || true
  fi
}

# ── Read state ────────────────────────────────────────────────
SCHEME=$(cat "$SCHEME_STATE" 2>/dev/null || echo "glassmorphism")
CURRENT_SCHEME=$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null || echo "'prefer-dark'")

if [ "$CURRENT_SCHEME" == "'prefer-dark'" ]; then
  TARGET_MODE="light"
else
  TARGET_MODE="dark"
fi

# Override via arguments
if [ "${1:-}" == "light" ] || [ "${1:-}" == "dark" ]; then
  TARGET_MODE="$1"
fi

mkdir -p "$(dirname "$SCHEME_STATE")" 2>/dev/null || true
if [ -n "${2:-}" ]; then
  SCHEME="$2"
  echo "$SCHEME" > "$SCHEME_STATE"
fi

echo "🎨 Activating: ${SCHEME^} (${TARGET_MODE} mode)…"
echo "$TARGET_MODE" > "$THEME_STATE"

# ────────────────────────────────────────────────────────────
# ──  LIGHT MODE  ──────────────────────────────────────────
# ────────────────────────────────────────────────────────────
if [ "$TARGET_MODE" == "light" ]; then

  # GTK color scheme
  gsettings set org.gnome.desktop.interface color-scheme 'prefer-light' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3' 2>/dev/null || true
  if [ -d "/usr/share/icons/Papirus-Light" ] || [ -d "$HOME/.local/share/icons/Papirus-Light" ]; then
    gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Light' 2>/dev/null || true
  fi
  gsettings set org.gnome.desktop.interface cursor-theme 'Bibata-Modern-Ice' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface cursor-size 24 2>/dev/null || true

  # ── Hyprland Lua theme ──
  if [ -f "$THEME_DIR/${SCHEME}-light.lua" ]; then
    cp "$THEME_DIR/${SCHEME}-light.lua" "$HYPR_THEME"
  elif [ -f "$THEME_DIR/light.lua" ]; then
    cp "$THEME_DIR/light.lua" "$HYPR_THEME"
  fi

  # Legacy .conf theme (if used)
  if [ -f "$THEME_DIR/${SCHEME}-light.conf" ]; then
    cp "$THEME_DIR/${SCHEME}-light.conf" "$HYPR_THEME_CONF"
  elif [ -f "$THEME_DIR/light.conf" ]; then
    cp "$THEME_DIR/light.conf" "$HYPR_THEME_CONF"
  fi

  # ── Waybar colors ──
  if [ -f "$WAYBAR_CONFIG/colors-${SCHEME}-light.css" ]; then
    cp "$WAYBAR_CONFIG/colors-${SCHEME}-light.css" "$WAYBAR_CONFIG/colors.css"
  elif [ -f "$WAYBAR_CONFIG/colors-light.css" ]; then
    cp "$WAYBAR_CONFIG/colors-light.css" "$WAYBAR_CONFIG/colors.css"
  fi
  pkill -SIGUSR2 waybar 2>/dev/null || true

  # ── Kitty colors ──
  if [ -f "$KITTY_CONFIG/${SCHEME}-light.conf" ]; then
    cp "$KITTY_CONFIG/${SCHEME}-light.conf" "$KITTY_CONFIG/theme.conf"
  elif [ -f "$KITTY_CONFIG/light-theme.conf" ]; then
    cp "$KITTY_CONFIG/light-theme.conf" "$KITTY_CONFIG/theme.conf"
  fi
  pkill -SIGUSR2 kitty 2>/dev/null || true

  # ── Rofi colors ──
  if [ -f "$ROFI_CONFIG/colors-${SCHEME}-light.rasi" ]; then
    (cd "$ROFI_CONFIG" && ln -sf "colors-${SCHEME}-light.rasi" colors.rasi)
  elif [ -f "$ROFI_CONFIG/colors-light.rasi" ]; then
    (cd "$ROFI_CONFIG" && ln -sf "colors-light.rasi" colors.rasi)
  fi

  # ── Alacritty colors ──
  if [ -f "$ALACRITTY_CONFIG/themes/${SCHEME}-light.toml" ]; then
    cp "$ALACRITTY_CONFIG/themes/${SCHEME}-light.toml" "$ALACRITTY_CONFIG/theme.toml"
  elif [ -f "$ALACRITTY_CONFIG/themes/light.toml" ]; then
    cp "$ALACRITTY_CONFIG/themes/light.toml" "$ALACRITTY_CONFIG/theme.toml"
  fi
  sleep 0.1
  touch "$ALACRITTY_CONFIG/alacritty.toml" 2>/dev/null || true

  # ── SwayNC colors & style ──
  if [ -f "$SWAYNC_CONFIG/colors-${SCHEME}-light.css" ]; then
    (cd "$SWAYNC_CONFIG" && ln -sf "colors-${SCHEME}-light.css" colors.css)
  elif [ -f "$SWAYNC_CONFIG/colors-light.css" ]; then
    (cd "$SWAYNC_CONFIG" && ln -sf "colors-light.css" colors.css)
  fi
  if pgrep -x swaync >/dev/null 2>&1; then
    swaync-client -rs 2>/dev/null || swaync-client -R 2>/dev/null || true
  fi

  # ── Hyprlock colors ── [NEW]
  if [ -f "$HYPRLOCK_DIR/hyprlock-colors-light.conf" ]; then
    cp "$HYPRLOCK_DIR/hyprlock-colors-light.conf" "$HYPRLOCK_DIR/hyprlock-colors.conf"
  fi

  # ── GTK3 headerbar patch ── [NEW]
  if [ -f "$HOME/.config/hypr/dotfiles-extra/gtk-3.0/gtk-light.css" ]; then
    cp "$HOME/.config/hypr/dotfiles-extra/gtk-3.0/gtk-light.css" "$GTK3_CONFIG/gtk.css"
  elif [ -f "$HOME/.local/share/arch-install/dotfiles/gtk/gtk-3.0/gtk-light.css" ]; then
    cp "$HOME/.local/share/arch-install/dotfiles/gtk/gtk-3.0/gtk-light.css" "$GTK3_CONFIG/gtk.css"
  fi

  # ── Kvantum Qt theme ── [NEW]
  if command -v kvantummanager &>/dev/null; then
    kvantummanager --set GlassmorphismLight 2>/dev/null || true
  fi

  # ── Superfile ──
  sed -i "s/^theme = \".*\"/theme = \"${SCHEME}-latte\"/" "$SUPERFILE_CONFIG/config.toml" 2>/dev/null || true

  # ── Wallpaper ──
  if [ -f "$HOME/.config/hypr/assets/${SCHEME}-light.jpg" ]; then
    apply_theme_wallpaper "$HOME/.config/hypr/assets/${SCHEME}-light.jpg"
  elif [ -f "$HOME/.config/hypr/assets/${SCHEME}-light.png" ]; then
    apply_theme_wallpaper "$HOME/.config/hypr/assets/${SCHEME}-light.png"
  else
    apply_theme_wallpaper "$HOME/.config/hypr/assets/Arch-Light.png"
  fi

  # Reload Hyprland config
  hyprctl reload 2>/dev/null || true

  notify_theme "🌅 Theme Activated" \
    "Scheme: ${SCHEME^} · Light Mode" \
    weather-clear-symbolic

# ────────────────────────────────────────────────────────────
# ──  DARK MODE  ───────────────────────────────────────────
# ────────────────────────────────────────────────────────────
else

  # GTK color scheme
  gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3-dark' 2>/dev/null || true
  if [ -d "/usr/share/icons/Papirus-Dark" ] || [ -d "$HOME/.local/share/icons/Papirus-Dark" ]; then
    gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Dark' 2>/dev/null || true
  fi
  gsettings set org.gnome.desktop.interface cursor-theme 'Bibata-Modern-Ice' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface cursor-size 24 2>/dev/null || true

  # ── Hyprland Lua theme ──
  if [ -f "$THEME_DIR/${SCHEME}-dark.lua" ]; then
    cp "$THEME_DIR/${SCHEME}-dark.lua" "$HYPR_THEME"
  elif [ -f "$THEME_DIR/dark.lua" ]; then
    cp "$THEME_DIR/dark.lua" "$HYPR_THEME"
  fi

  if [ -f "$THEME_DIR/${SCHEME}-dark.conf" ]; then
    cp "$THEME_DIR/${SCHEME}-dark.conf" "$HYPR_THEME_CONF"
  elif [ -f "$THEME_DIR/dark.conf" ]; then
    cp "$THEME_DIR/dark.conf" "$HYPR_THEME_CONF"
  fi

  # ── Waybar colors ──
  if [ -f "$WAYBAR_CONFIG/colors-${SCHEME}-dark.css" ]; then
    cp "$WAYBAR_CONFIG/colors-${SCHEME}-dark.css" "$WAYBAR_CONFIG/colors.css"
  elif [ -f "$WAYBAR_CONFIG/colors-dark.css" ]; then
    cp "$WAYBAR_CONFIG/colors-dark.css" "$WAYBAR_CONFIG/colors.css"
  fi
  pkill -SIGUSR2 waybar 2>/dev/null || true

  # ── Kitty colors ──
  if [ -f "$KITTY_CONFIG/${SCHEME}-dark.conf" ]; then
    cp "$KITTY_CONFIG/${SCHEME}-dark.conf" "$KITTY_CONFIG/theme.conf"
  elif [ -f "$KITTY_CONFIG/dark-theme.conf" ]; then
    cp "$KITTY_CONFIG/dark-theme.conf" "$KITTY_CONFIG/theme.conf"
  fi
  pkill -SIGUSR2 kitty 2>/dev/null || true

  # ── Rofi colors ──
  if [ -f "$ROFI_CONFIG/colors-${SCHEME}-dark.rasi" ]; then
    (cd "$ROFI_CONFIG" && ln -sf "colors-${SCHEME}-dark.rasi" colors.rasi)
  elif [ -f "$ROFI_CONFIG/colors-dark.rasi" ]; then
    (cd "$ROFI_CONFIG" && ln -sf "colors-dark.rasi" colors.rasi)
  fi

  # ── Alacritty colors ──
  if [ -f "$ALACRITTY_CONFIG/themes/${SCHEME}-dark.toml" ]; then
    cp "$ALACRITTY_CONFIG/themes/${SCHEME}-dark.toml" "$ALACRITTY_CONFIG/theme.toml"
  elif [ -f "$ALACRITTY_CONFIG/themes/dark.toml" ]; then
    cp "$ALACRITTY_CONFIG/themes/dark.toml" "$ALACRITTY_CONFIG/theme.toml"
  fi
  sleep 0.1
  touch "$ALACRITTY_CONFIG/alacritty.toml" 2>/dev/null || true

  # ── SwayNC colors & style ──
  if [ -f "$SWAYNC_CONFIG/colors-${SCHEME}-dark.css" ]; then
    (cd "$SWAYNC_CONFIG" && ln -sf "colors-${SCHEME}-dark.css" colors.css)
  elif [ -f "$SWAYNC_CONFIG/colors-dark.css" ]; then
    (cd "$SWAYNC_CONFIG" && ln -sf "colors-dark.css" colors.css)
  fi
  if pgrep -x swaync >/dev/null 2>&1; then
    swaync-client -rs 2>/dev/null || swaync-client -R 2>/dev/null || true
  fi

  # ── Hyprlock colors ── [NEW]
  if [ -f "$HYPRLOCK_DIR/hyprlock-colors-dark.conf" ]; then
    cp "$HYPRLOCK_DIR/hyprlock-colors-dark.conf" "$HYPRLOCK_DIR/hyprlock-colors.conf"
  fi

  # ── GTK3 headerbar patch ── [NEW]
  if [ -f "$HOME/.config/hypr/dotfiles-extra/gtk-3.0/gtk-dark.css" ]; then
    cp "$HOME/.config/hypr/dotfiles-extra/gtk-3.0/gtk-dark.css" "$GTK3_CONFIG/gtk.css"
  elif [ -f "$HOME/.local/share/arch-install/dotfiles/gtk/gtk-3.0/gtk-dark.css" ]; then
    cp "$HOME/.local/share/arch-install/dotfiles/gtk/gtk-3.0/gtk-dark.css" "$GTK3_CONFIG/gtk.css"
  fi

  # ── Kvantum Qt theme ── [NEW]
  if command -v kvantummanager &>/dev/null; then
    kvantummanager --set GlassmorphismDark 2>/dev/null || true
  fi

  # ── Superfile ──
  sed -i "s/^theme = \".*\"/theme = \"${SCHEME}\"/" "$SUPERFILE_CONFIG/config.toml" 2>/dev/null || true

  # ── Wallpaper ──
  if [ -f "$HOME/.config/hypr/assets/${SCHEME}-dark.jpg" ]; then
    apply_theme_wallpaper "$HOME/.config/hypr/assets/${SCHEME}-dark.jpg"
  elif [ -f "$HOME/.config/hypr/assets/${SCHEME}-dark.png" ]; then
    apply_theme_wallpaper "$HOME/.config/hypr/assets/${SCHEME}-dark.png"
  else
    apply_theme_wallpaper "$HOME/.config/hypr/assets/Arch-Dark.png"
  fi

  # Reload Hyprland config
  hyprctl reload 2>/dev/null || true

  notify_theme "🌙 Theme Activated" \
    "Scheme: ${SCHEME^} · Dark Mode" \
    weather-clear-night-symbolic

fi

echo "✓ Theme switch complete: ${SCHEME} (${TARGET_MODE})"

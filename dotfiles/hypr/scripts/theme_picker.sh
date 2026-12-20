#!/usr/bin/env bash
# ╔══════════════════════════════════════╗
# ║        Theme Scheme Picker           ║
# ║  Select & Apply Desktop Color Scheme ║
# ╚══════════════════════════════════════╝

set -euo pipefail

SCRIPTS_DIR="$HOME/.config/hypr/scripts"
ROFI_CONFIG="$HOME/.config/rofi"

CURRENT_MODE=$(cat "${XDG_CACHE_HOME:-$HOME/.cache}/theme_mode" 2>/dev/null || echo "dark")
ACTIVE_SCHEME=$(cat "${XDG_CACHE_HOME:-$HOME/.cache}/theme_scheme" 2>/dev/null || echo "glassmorphism")

format_scheme_row() {
    local id="$1" icon="$2" label="$3" desc="$4"
    local dark_color="$5" light_color="$6"
    local c1="$dark_color"
    if [[ "$CURRENT_MODE" == "light" ]]; then
        c1="$light_color"
    fi
    local badge=""
    [[ "$ACTIVE_SCHEME" == "$id" ]] && badge=" [active]"
    local safe_label="${label//&/&amp;}"
    safe_label="${safe_label//</&lt;}"
    safe_label="${safe_label//>/&gt;}"
    local safe_desc="${desc//&/&amp;}"
    safe_desc="${safe_desc//</&lt;}"
    safe_desc="${safe_desc//>/&gt;}"
    printf "<span foreground='%s'>%s</span>  <span foreground='%s'><b>%s</b></span> — %s%s\n" \
        "$c1" "$icon" "$c1" "$safe_label" "$safe_desc" "$badge"
}

options="$(
    format_scheme_row "catppuccin"    "󰏘" "Catppuccin"    "Soothing pastel aesthetic"      "#89b4fa" "#1554cf"
    format_scheme_row "tokyonight"    "󰖔" "Tokyo Night"   "Neon synthwave aesthetic"       "#7aa2f7" "#1858b5"
    format_scheme_row "gruvbox"       "󰖙" "Gruvbox"       "Retro warm earthy aesthetic"    "#fe8019" "#9d3403"
    format_scheme_row "everforest"    "󰌪" "Everforest"    "Soft natural green aesthetic"   "#a7c080" "#516400"
    format_scheme_row "nord"          "󰖲" "Nord"          "Cool arctic ice aesthetic"      "#88c0d0" "#345680"
    format_scheme_row "rose-pine"     "󰸉" "Rosé Pine"     "Dreamy pastel rose & pine"      "#ebbcba" "#8c3852"
    format_scheme_row "glassmorphism" "󰖟" "Glassmorphism" "Frosted modern Lumina glass"    "#818cf8" "#4338ca"
    format_scheme_row "default"       "󰍹" "Default"       "Classic clean desktop palette"  "#7aa2f7" "#0052a8"
)"

ROFI_COLOR_ARGS=()
ROFI_CACHE_COLORS="${XDG_CACHE_HOME:-$HOME/.cache}/arch-theme/rofi-colors.rasi"
[[ -s "$ROFI_CACHE_COLORS" ]] && ROFI_COLOR_ARGS=(-theme-str "$(cat "$ROFI_CACHE_COLORS")")

selection=$(printf '%b\n' "$options" | rofi -dmenu -i -markup-rows \
  -p "󰸉  Theme Schemes" \
  -theme "$ROFI_CONFIG/theme-picker.rasi" \
  "${ROFI_COLOR_ARGS[@]}") || true

case "$selection" in
  *"Catppuccin"*)
    scheme="catppuccin"
    ;;
  *"Tokyo Night"*)
    scheme="tokyonight"
    ;;
  *"Gruvbox"*)
    scheme="gruvbox"
    ;;
  *"Everforest"*)
    scheme="everforest"
    ;;
  *"Nord"*)
    scheme="nord"
    ;;
  *"Rosé Pine"*)
    scheme="rose-pine"
    ;;
  *"Glassmorphism"*)
    scheme="glassmorphism"
    ;;
  *"Default"*)
    scheme="default"
    ;;
  *)
    exit 0
    ;;
esac

# Ask mode: Dark or Light
if [[ "$CURRENT_MODE" == "light" ]]; then
    mode_options="<span foreground='#4338ca'>󰖔</span>  Dark Variant
<span foreground='#9a4607'>󰖙</span>  Light Variant"
else
    mode_options="<span foreground='#818cf8'>󰖔</span>  Dark Variant
<span foreground='#fde68a'>󰖙</span>  Light Variant"
fi

mode_selection=$(echo -e "$mode_options" | rofi -dmenu -i -markup-rows \
  -p "󰏘  Select Variant" \
  -theme "$ROFI_CONFIG/floating-menu.rasi" \
  "${ROFI_COLOR_ARGS[@]}") || true

case "$mode_selection" in
  *"Dark"*)
    mode="dark"
    ;;
  *"Light"*)
    mode="light"
    ;;
  *)
    # Fallback to current mode
    CURRENT_SCHEME=$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null || echo "'prefer-dark'")
    if [ "$CURRENT_SCHEME" == "'prefer-dark'" ]; then
      mode="dark"
    else
      mode="light"
    fi
    ;;
esac

bash "$SCRIPTS_DIR/toggle_theme.sh" "$mode" "$scheme"

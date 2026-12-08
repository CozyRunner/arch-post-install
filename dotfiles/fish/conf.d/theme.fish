# Dynamically apply Light or Dark Fish command/syntax colors and sync on theme toggle
function _arch_apply_fish_theme --on-event fish_prompt
    set -l cache_root "$XDG_CACHE_HOME"
    if test -z "$cache_root"
        set cache_root "$HOME/.cache"
    end

    set -l mode_file "$cache_root/theme_mode"
    set -l mode "dark"
    if test -f "$mode_file"
        set -l raw (string trim -- (command cat "$mode_file" 2>/dev/null))
        if test "$raw" = "light" -o "$raw" = "dark"
            set mode "$raw"
        end
    else if type -q gsettings
        set -l cs (gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null)
        if string match -q "*prefer-light*" -- "$cs"
            set mode "light"
        end
    end

    set -l scheme ""
    if test -f "$cache_root/theme_scheme"
        set scheme (string trim -- (command cat "$cache_root/theme_scheme" 2>/dev/null))
    end

    set -l state_key "$mode:$scheme"
    if test "$state_key" = "$_arch_fish_theme_state"
        return
    end
    set -g _arch_fish_theme_state "$state_key"

    set -l fish_dir (path dirname (path dirname (status --current-filename)))
    if test "$mode" = "light"
        if test "$scheme" = "catppuccin" -a -f "$fish_dir/themes/catppuccin_latte.fish"
            source "$fish_dir/themes/catppuccin_latte.fish"
        else if test -f "$fish_dir/themes/light.fish"
            source "$fish_dir/themes/light.fish"
        end
    else
        if test "$scheme" = "catppuccin" -a -f "$fish_dir/themes/catppuccin_mocha.fish"
            source "$fish_dir/themes/catppuccin_mocha.fish"
        else if test -f "$fish_dir/themes/dark.fish"
            source "$fish_dir/themes/dark.fish"
        end
    end
end

_arch_apply_fish_theme

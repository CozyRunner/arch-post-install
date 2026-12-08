# oh-my-posh initialization (tracks light/dark mode dynamically via cached config)
if status is-interactive
    set -l cache_root "$XDG_CACHE_HOME"
    if test -z "$cache_root"
        set cache_root "$HOME/.cache"
    end

    set -l mode "dark"
    if test -f "$cache_root/theme_mode"
        set -l raw (string trim -- (command cat "$cache_root/theme_mode" 2>/dev/null))
        if test "$raw" = "light" -o "$raw" = "dark"
            set mode "$raw"
        end
    else if type -q gsettings
        set -l cs (gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null)
        if string match -q "*prefer-light*" -- "$cs"
            set mode "light"
        end
    end

    set -l cache_dir "$cache_root/arch-theme"
    set -l omp_cfg "$cache_dir/ohmyposh.omp.json"
    if not test -s "$omp_cfg"
        mkdir -p "$cache_dir" 2>/dev/null
        if test "$mode" = "light" -a -f ~/.config/ohmyposh/latte.omp.json
            cp ~/.config/ohmyposh/latte.omp.json "$omp_cfg" 2>/dev/null
        else if test -f ~/.config/ohmyposh/theme.json
            cp ~/.config/ohmyposh/theme.json "$omp_cfg" 2>/dev/null
        end
    end

    if not test -s "$omp_cfg"
        if test "$mode" = "light" -a -f ~/.config/ohmyposh/latte.omp.json
            set omp_cfg ~/.config/ohmyposh/latte.omp.json
        else
            set omp_cfg ~/.config/ohmyposh/theme.json
        end
    end

    oh-my-posh init fish --config "$omp_cfg" | source
end

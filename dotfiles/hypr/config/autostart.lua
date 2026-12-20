-- #################
-- ### AUTOSTART ###
-- #################

-- See https://wiki.hypr.land/Configuring/Basics/Autostart/

hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP=Hyprland")
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("~/.config/hypr/scripts/xdg-portal-hyprland.sh")

    -- Initialize theme cache BEFORE launching waybar/swaync to eliminate cold-start CSS races
    hl.exec_cmd("~/.config/hypr/scripts/sync_theme.sh --init && (~/.config/waybar/scripts/waybar_mode.sh launch || waybar -s ~/.cache/arch-theme/waybar-style.css || waybar)")
    hl.exec_cmd("~/.config/hypr/scripts/sync_theme.sh --init && (command -v swaync >/dev/null 2>&1 && (swaync -s ~/.cache/arch-theme/swaync-style.css || swaync) || dunst)")
    hl.exec_cmd("~/.config/hypr/scripts/wonderwall.sh ensure-conf && hyprpaper")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("/usr/bin/kwalletd6")
    hl.exec_cmd("/usr/lib/pam_kwallet_init")
    hl.exec_cmd("/usr/lib/polkit-kde-authentication-agent-1")

    -- Restore GTK/icon/cursor settings saved by nwg-look (dconf-backed).
    -- Do NOT hardcode theme names here — that would override nwg-look on every login.
    hl.exec_cmd("~/.config/hypr/scripts/apply-gtk-settings.sh")

    -- Start Clipse clipboard manager daemon
    hl.exec_cmd("clipse -listen")
end)

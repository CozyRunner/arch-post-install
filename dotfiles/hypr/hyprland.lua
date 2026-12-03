-- #######################################################################################
-- HYPRLAND MAIN CONFIGURATION (LUA)
-- #######################################################################################

-- Refer to the wiki for more information.
-- https://wiki.hypr.land/Configuring/Start/

-- Add ~/.config/hypr to Lua module search path
local config_dir = os.getenv("HOME") .. "/.config/hypr/"
package.path = config_dir .. "?.lua;" .. config_dir .. "?/init.lua;" .. package.path

-- Core configurations
require("config.monitors")
require("config.programs")
require("config.env")
require("config.autostart")
require("config.permissions")
require("config.looknfeel")
require("config.input")
require("config.rules")

-- Keybindings
require("config.keybinds")

-- Active Theme (prefer runtime cache override so dotfiles stay git-clean)
local theme_cache = (os.getenv("XDG_CACHE_HOME") or (os.getenv("HOME") .. "/.cache")) .. "/arch-theme/theme.lua"
local theme_fh = io.open(theme_cache, "r")
if theme_fh then
    theme_fh:close()
    dofile(theme_cache)
else
    require("theme")
end

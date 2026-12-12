-- ################################################################################
-- # KEYBINDINGS MODULE LOADER
-- ################################################################################

require("config.keybinds.core")
require("config.keybinds.media")
require("config.keybinds.utilities")
require("config.keybinds.personal")
pcall(require, "config.keybinds.user_overrides")

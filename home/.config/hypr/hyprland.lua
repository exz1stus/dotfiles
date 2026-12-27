-- Hyprland config (native, no shell framework)
-- Wiki: https://wiki.hypr.land/configuring/
-- Every module lives in ./conf/ ; edit those, not this file.

require("conf.theme")      -- colors (Catppuccin Mocha) + default apps
require("conf.monitors")
require("conf.edges")      -- cursor jumps across mismatched monitor edges
require("conf.autostart")
require("conf.look")       -- gaps, borders, blur, animations
require("conf.input")
require("conf.actions")   -- every keybind: actions/*.lua + keymap.json (view/edit: SUPER + /)
require("conf.rules")      -- window + layer rules
require("conf.games")      -- Steam games open on their own workspace
require("conf.demos")      -- breasts Godot demo opens on workspace 5

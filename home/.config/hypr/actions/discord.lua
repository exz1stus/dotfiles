-- Discord runs as a native Wayland client, so its own "global" keybinds only fire while a
-- Discord window has focus. Hyprland catches the key instead and sends Discord's built-in
-- in-app shortcut (Ctrl+Shift+M = toggle mute) straight to its window, focused or not.
--
-- Right Alt is bound by keycode (code:108): it is Alt_R in `us` but AltGr
-- (ISO_Level3_Shift) in ua / ru / pl, so a keysym bind would break on layout switch.
-- non_consuming: the key still reaches apps, so AltGr letters (ą, ł, ...) keep working;
-- they also toggle mute, so in Polish pick another key with `keybinds` (SUPER + /).
local def = Actions.group("Discord")
local DISCORD = "class:^(discord)$"
def{ "discord.mute",   "Discord: toggle mute (works unfocused)", "code:108",
     run = hl.dsp.send_shortcut({ mods = "CTRL SHIFT", key = "M", window = DISCORD }),
     opts = { non_consuming = true } }
def{ "discord.deafen", "Discord: toggle deafen (works unfocused)", nil,
     run = hl.dsp.send_shortcut({ mods = "CTRL SHIFT", key = "D", window = DISCORD }) }

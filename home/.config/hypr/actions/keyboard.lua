-- Keyboard layouts (the list is kb_layout in conf/input.lua: us, ua, ru, pl).
-- Alt+Shift (either order, either side) flips only between us and ua; ru / pl are picked
-- with the mouse from the waybar language label. non_consuming: apps still see the keys,
-- so their own Alt+Shift+X shortcuts keep working.
local def = Actions.group("Keyboard")
def{ "kb.toggle", "Keyboard layout us / ua",
     { "ALT + Shift_L", "ALT + Shift_R", "SHIFT + Alt_L", "SHIFT + Alt_R" },
     cmd = BIN .. "kb-layout toggle", opts = { non_consuming = true } }

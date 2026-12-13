-- https://wiki.hypr.land/configuring/core/monitors/
-- List outputs with:  hyprctl monitors
-- Laptop panel: 1920x1080 @144Hz. scale "auto" picks 1.5 here; try 1.25 if you want more space.
hl.monitor({ output = "eDP-1", mode = "1920x1080@144", position = "0x0", scale = "auto" })

-- Any other monitor you plug in: best mode, placed to the right
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

-- https://wiki.hypr.land/configuring/core/monitors/
-- List outputs and their modes with:  hyprctl monitors all

-- Laptop panel (left): 1920x1080 @144Hz, scale 1.5 -> 1280x720 logical
hl.monitor({ output = "eDP-1", mode = "1920x1080@144", position = "0x0",    scale = 1.5 })

-- Main display (right of the laptop): 1440p @165Hz
hl.monitor({ output = "DP-1",  mode = "2560x1440@165", position = "1280x0", scale = 1 })

-- Anything else you plug in: best mode, placed to the right
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

-- Workspaces 1-5 on the main display, 6-10 on the laptop.
-- If DP-1 is unplugged, its workspaces move to the laptop automatically.
for i = 1, 10 do
    hl.workspace_rule({
        workspace = tostring(i),
        monitor   = (i <= 5) and "DP-1" or "eDP-1",
        default   = (i == 1 or i == 6),
    })
end

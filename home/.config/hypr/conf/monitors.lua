-- https://wiki.hypr.land/configuring/core/monitors/
-- List outputs and their modes with:  hyprctl monitors all
--
-- Just change `scale` (1, 1.25, 1.5, 2 ...) below; positions are computed so the
-- screens always touch. Layout size = resolution / scale.

local LAPTOP = { output = "eDP-1", w = 1920, h = 1080, hz = 144, scale = 1 }    -- left
local MAIN   = { output = "DP-1",  w = 2560, h = 1440, hz = 165, scale = 1 }    -- right, main

-- Vertical alignment of the laptop next to the main screen: "top", "center" or "bottom"
local ALIGN = "top"

local function logical(m) return math.floor(m.w / m.scale + 0.5), math.floor(m.h / m.scale + 0.5) end
local lw, lh = logical(LAPTOP)
local _,  mh = logical(MAIN)
local ly = (ALIGN == "bottom" and mh - lh) or (ALIGN == "center" and math.floor((mh - lh) / 2)) or 0

local function mon(m, x, y)
    hl.monitor({ output = m.output, mode = m.w .. "x" .. m.h .. "@" .. m.hz,
                 position = x .. "x" .. y, scale = m.scale })
end
mon(LAPTOP, 0, ly)
mon(MAIN, lw, 0)

-- Anything else you plug in: best mode, placed to the right
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

-- Workspaces 1-5 on the main display, 6-10 on the laptop.
-- If DP-1 is unplugged, its workspaces move to the laptop automatically.
for i = 1, 10 do
    hl.workspace_rule({
        workspace = tostring(i),
        monitor   = (i <= 5) and MAIN.output or LAPTOP.output,
        default   = (i == 1 or i == 6),
    })
end

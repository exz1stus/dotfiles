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

-- Workspaces follow the screens you have (switches live on plug / unplug):
--   laptop + external  -> 1-5 on the external, 6-10 on the laptop
--   one screen only    -> 1-10 all on that screen, starting at 1
-- "Persistent" ones always show in waybar (it reads these rules).
local PERSIST = 5           -- 1..PERSIST always shown on the main / only screen
local PERSIST_LAPTOP = 8    -- 6..PERSIST_LAPTOP always shown on the laptop when docked
local IGNORE = "^HEADLESS"  -- virtual outputs (screen sharing etc.) don't count as a screen

local rules, mode = {}, nil  -- rule sets by mode key, created on first use (rules can only be disabled)

local function screens()
    local ext, laptop, any
    for _, m in ipairs(hl.get_monitors()) do
        if m.enabled and not m.is_mirror and not m.name:match(IGNORE) then
            any = any or m.name
            if m.name == LAPTOP.output then laptop = m.name elseif not ext then ext = m.name end
            if m.focused then any = m.name end
        end
    end
    return ext, laptop, any
end

-- workspace id -> monitor name for the current set of screens
local function layout()
    local ext, laptop, any = screens()
    local map = {}
    for i = 1, 10 do
        if ext and laptop then map[i] = (i <= 5) and ext or laptop else map[i] = any end
    end
    return map, (ext and laptop) and ("dual:" .. ext) or ("single:" .. tostring(any)), ext and laptop
end

local function apply(plugged)
    local map, key, dual = layout()
    if not map[1] or key == mode then return end
    mode = key
    for k, set in pairs(rules) do
        for _, r in ipairs(set) do r:set_enabled(k == key) end
    end
    if not rules[key] then
        local set = {}
        for i = 1, 10 do
            set[i] = hl.workspace_rule({
                workspace  = tostring(i),
                monitor    = map[i],
                default    = (i == 1) or (dual and i == 6),
                persistent = (i <= PERSIST) or (dual and i >= 6 and i <= PERSIST_LAPTOP),
            })
        end
        rules[key] = set
    end
    -- Move workspaces that already exist to the screen they now belong to.
    for _, ws in ipairs(hl.get_workspaces()) do
        local want = ws.id and map[ws.id]
        if want and ws.monitor and ws.monitor.name ~= want then
            hl.dispatch(hl.dsp.workspace.move({ workspace = ws.id, monitor = want }))
        end
    end
    -- Just docked: show the first workspace of each screen.
    if dual and plugged then
        hl.dispatch(hl.dsp.focus({ workspace = 6 }))
        hl.dispatch(hl.dsp.focus({ workspace = 1 }))
    end
end

local function later() hl.timer(function() pcall(apply, true) end, { timeout = 300, type = "oneshot" }) end
hl.on("monitor.added", later)
hl.on("monitor.removed", later)
-- `--verify-config` has no monitors (and crashes on timers): apply at launch then.
if #hl.get_monitors() > 0 then apply() else hl.on("hyprland.start", function() apply(true) end) end

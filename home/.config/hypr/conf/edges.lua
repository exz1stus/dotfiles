-- "Ease cursor movement between displays" (like Windows 11).
-- Monitors of different sizes only share part of an edge; outside that part
-- the edge is a wall. When the cursor touches a wall that has a monitor on
-- the other side, it jumps to the NEAREST point of that monitor.
-- Works for left/right/top/bottom neighbours and adapts to monitors.lua.
-- Side effect: resting the cursor on the very last pixel of a wall jumps it.

local POLL_MS = 15   -- ~66 checks per second; negligible CPU

-- Layout (logical) size of a monitor. `width` may be raw pixels or already
-- scaled depending on Hyprland version: if it equals the raw mode, divide.
local function geom(m)
    local w, h = m.width, m.height
    if m.mode and m.mode.width == w and m.mode.height == h and m.scale and m.scale ~= 1 then
        w, h = math.floor(w / m.scale + 0.5), math.floor(h / m.scale + 0.5)
    end
    return { name = m.name, x = m.x, y = m.y, w = w, h = h }
end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

local function covered(mons, x, y)
    for _, m in ipairs(mons) do
        if x >= m.x and x < m.x + m.w and y >= m.y and y < m.y + m.h then return m end
    end
end

local function tick()
    local p = hl.get_cursor_pos()
    if not p then return end
    local mons = {}
    for _, m in ipairs(hl.get_monitors()) do
        if m.enabled and not m.is_mirror then mons[#mons + 1] = geom(m) end
    end
    if #mons < 2 then return end

    local c = covered(mons, p.x, p.y)
    if not c then return end
    local px, py = math.floor(p.x), math.floor(p.y)

    -- For each wall of the current monitor: { at wall?, point beyond, how to find neighbour + target }
    local best, bestDist
    local function consider(n, tx, ty, dist)
        if not bestDist or dist < bestDist then best, bestDist = { tx, ty }, dist end
    end
    for _, n in ipairs(mons) do
        if n ~= c then
            -- neighbour on the left
            if px == c.x and n.x + n.w == c.x and not covered(mons, c.x - 1, py) then
                local ty = clamp(py, n.y, n.y + n.h - 1)
                consider(n, n.x + n.w - 1, ty, math.abs(ty - py))
            end
            -- neighbour on the right
            if px == c.x + c.w - 1 and n.x == c.x + c.w and not covered(mons, c.x + c.w, py) then
                local ty = clamp(py, n.y, n.y + n.h - 1)
                consider(n, n.x, ty, math.abs(ty - py))
            end
            -- neighbour above
            if py == c.y and n.y + n.h == c.y and not covered(mons, px, c.y - 1) then
                local tx = clamp(px, n.x, n.x + n.w - 1)
                consider(n, tx, n.y + n.h - 1, math.abs(tx - px))
            end
            -- neighbour below
            if py == c.y + c.h - 1 and n.y == c.y + c.h and not covered(mons, px, c.y + c.h) then
                local tx = clamp(px, n.x, n.x + n.w - 1)
                consider(n, tx, n.y, math.abs(tx - px))
            end
        end
    end
    if best then hl.dispatch(hl.dsp.cursor.move({ x = best[1], y = best[2] })) end
end

local function start()
    -- Config reloads re-run this file: stop the previous timer first.
    if _G.__edge_ease_timer then _G.__edge_ease_timer:set_enabled(false) end
    _G.__edge_ease_timer = hl.timer(function()
        local ok = pcall(tick)    -- never let an error break the compositor loop
        if not ok then _G.__edge_ease_errors = (_G.__edge_ease_errors or 0) + 1 end
    end, { timeout = POLL_MS, type = "repeat" })
end

-- `Hyprland --verify-config` segfaults on any hl.timer (Hyprland 0.57 bug), and
-- has no monitors. So: live reload -> start now; fresh login -> start on launch.
if #hl.get_monitors() > 0 then start() else hl.on("hyprland.start", start) end

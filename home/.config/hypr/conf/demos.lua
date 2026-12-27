-- The breasts Godot demo opens on workspace 5 and leaves the current workspace alone.
-- The running game's window class is the project name (Wayland app id / X11 class).
-- A late title or an empty initial class still gets moved, matched by the process path.

local PROJECT = "/Projects/breasts"

local function cmdline(pid)
    local f = io.open("/proc/" .. pid .. "/cmdline", "r")
    if not f then return "" end
    local cmd = (f:read("a") or ""):gsub("%z", " ")
    f:close()
    return cmd
end

local function breasts_demo(w)
    if not w or not w.pid or w.pid <= 0 then return false end
    local class = w.class or ""
    local title = w.title or ""
    if class == "Breasts" or title:match("^Breasts") then return true end
    local cmd = cmdline(w.pid)
    if not cmd:find("godot", 1, true) then return false end
    if cmd:find("%-%-editor") then return false end
    return cmd:find(PROJECT, 1, true) ~= nil
end

local function park(w)
    if not breasts_demo(w) then return end
    if w.workspace and not w.workspace.special and w.workspace.id == 5 then return end
    hl.dispatch(hl.dsp.window.move({
        window = "address:" .. w.address,
        workspace = 5,
        follow = false,
    }))
end

hl.window_rule({
    name = "breasts-demo",
    match = { class = "^Breasts$" },
    workspace = "5 silent",
    suppress_event = "activatefocus",
})

hl.on("window.open", park)
hl.on("window.title", park)

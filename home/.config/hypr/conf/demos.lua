-- Godot demos open on workspace 5 and leave the current workspace alone.
-- The running game's window class is the project name (Wayland app id / X11 class).
-- A late title or an empty initial class still gets moved, matched by the process path.
-- Match the class or a title that starts with the project name. Never a title that merely
-- contains "godot" or "breast": that caught the kitty terminal whose title includes the project.

local PROJECTS = {
    { class = "Breasts", path = "/Projects/breasts" },
    { class = "Machine Canyon", path = "/Projects/machine-canyon" },
}

local function cmdline(pid)
    local f = io.open("/proc/" .. pid .. "/cmdline", "r")
    if not f then return "" end
    local cmd = (f:read("a") or ""):gsub("%z", " ")
    f:close()
    return cmd
end

local function demo(w)
    if not w or not w.pid or w.pid <= 0 then return false end
    local class = w.class or ""
    local title = w.title or ""
    for _, p in ipairs(PROJECTS) do
        if class == p.class or title:match("^" .. p.class) then return true end
    end
    local cmd = cmdline(w.pid)
    if not cmd:find("godot", 1, true) then return false end
    if cmd:find("%-%-editor") then return false end
    for _, p in ipairs(PROJECTS) do
        if cmd:find(p.path, 1, true) then return true end
    end
    return false
end

local function park(w)
    if not demo(w) then return end
    if w.workspace and not w.workspace.special and w.workspace.id == 5 then return end
    hl.dispatch(hl.dsp.window.move({
        window = "address:" .. w.address,
        workspace = 5,
        follow = false,
    }))
end

hl.window_rule({
    name = "godot-demo",
    match = { class = "^(Breasts|Machine Canyon)$" },
    workspace = "5 silent",
    no_initial_focus = true,
    no_focus = true,
    suppress_event = "activatefocus",
})

hl.on("window.open", park)
hl.on("window.title", park)

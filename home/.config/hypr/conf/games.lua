-- Steam games open on their own workspace: the first empty one on the current screen.
--
-- Steam puts SteamAppId in the environment of every game it starts, native or Proton,
-- so no list of window classes is needed. Steam's own windows don't have it.
-- More windows of the same game (launcher, then the game) join the first one.

local function app_id(w)
    local id = w.class:match("^steam_app_([1-9]%d*)$")
    if id or not w.pid or w.pid <= 0 then return id end
    local f = io.open("/proc/" .. w.pid .. "/environ", "r"); if not f then return nil end
    local env = "\0" .. (f:read("a") or ""); f:close()
    return env:match("%zSteamAppId=([1-9]%d*)")
end

hl.on("window.open", function(w)
    if not w or not w.workspace or w.workspace.special then return end
    if w.class == "" and w.title == "" then return end   -- X11 menus and tooltips
    local id = app_id(w); if not id then return end

    local target, alone = nil, true
    for _, o in ipairs(hl.get_windows()) do
        if o.address ~= w.address and o.workspace then
            if o.workspace.id == w.workspace.id then alone = false end
            if not target and not o.workspace.special and app_id(o) == id then target = o.workspace.id end
        end
    end
    if target == w.workspace.id or (alone and not target) then return end   -- already in place
    hl.dispatch(hl.dsp.window.move({ window = "address:" .. w.address, workspace = target or "emptym" }))
end)

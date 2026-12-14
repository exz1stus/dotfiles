-- Action registry: the one place where everything a key can do is defined.
--
--   actions/*.lua    Action definitions, loaded in name order. Each file does
--                    `local A = Actions` and calls A.define{...}. New tools add
--                    their own file here instead of calling hl.bind directly.
--   keymap.json      Your changes: rebinds ("keys") and your own command actions
--                    ("actions"). Written by the `keybinds` tool; fine to edit by hand.
--
-- An action:
--   A.define{
--     id    = "app.terminal",        -- unique, dotted; used by keymap.json and `keybinds run`
--     group = "Apps",                -- section in the viewer (or use A.group, below)
--     desc  = "Terminal",            -- what it does, shown everywhere
--     keys  = { "SUPER + Return" },  -- default keys: a string, a list, or none
--     -- what it does, exactly one of:
--     run   = hl.dsp.window.close(), -- a Hyprland dispatcher, or a Lua function
--     cmd   = "kitty",               -- a shell command
--     -- with cmd only:
--     app   = true,                  -- start through uwsm (GUI apps get their own scope)
--     term  = true,                  -- run inside the terminal
--     opts  = { repeating = true },  -- hl.bind options (locked, repeating, mouse, release, ...)
--   }
--   A.group("Apps")  returns a define() with the group filled in, and also takes
--   the short form  def{ "app.terminal", "Terminal", "SUPER + Return", cmd = "kitty", app = true }.
--
-- At the end, A.apply() binds every action and writes the registry for tools to
-- $XDG_RUNTIME_DIR/hypr-actions.json. Live Lua: hyprctl eval 'Actions.run("app.terminal")'.

local A = { list = {}, by_id = {}, files = {}, errors = {}, conflicts = {} }
Actions = A

local CONFIG = os.getenv("HOME") .. "/.config/hypr/"
A.DIR     = CONFIG .. "actions/"
A.KEYMAP  = CONFIG .. "keymap.json"
A.EXPORT  = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr-actions.json"

local MODS = { "SUPER", "CTRL", "ALT", "SHIFT" }
local MOD_ALIAS = { SUPER = "SUPER", WIN = "SUPER", LOGO = "SUPER", MOD4 = "SUPER",
                    CTRL = "CTRL", CONTROL = "CTRL", ALT = "ALT", MOD1 = "ALT", SHIFT = "SHIFT" }

---------------------------------------------------------------- JSON (tiny)
local json = {}
local ESC = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
function json.encode(v)
    local t = type(v)
    if t == "nil" then return "null"
    elseif t == "boolean" or t == "number" then return tostring(v)
    elseif t == "string" then
        return '"' .. v:gsub('[%c"\\]', function(c) return ESC[c] or string.format("\\u%04x", c:byte()) end) .. '"'
    elseif t == "table" then
        if next(v) == nil then return v.__object and "{}" or "[]" end
        if #v > 0 then
            local out = {}
            for i, x in ipairs(v) do out[i] = json.encode(x) end
            return "[" .. table.concat(out, ",") .. "]"
        end
        local keys, out = {}, {}
        for k in pairs(v) do if k ~= "__object" then keys[#keys + 1] = tostring(k) end end
        table.sort(keys)
        for _, k in ipairs(keys) do out[#out + 1] = json.encode(k) .. ":" .. json.encode(v[k]) end
        return "{" .. table.concat(out, ",") .. "}"
    end
    return "null"
end
function json.decode(s)
    local i = 1
    local function ws() i = s:find("[^ \t\r\n]", i) or #s + 1 end
    local function err(m) error(("keymap.json: %s at character %d"):format(m, i), 0) end
    local value
    local function str()
        local out = {}
        i = i + 1
        while true do
            local c = s:sub(i, i)
            if c == "" then err("unterminated string") end
            if c == '"' then i = i + 1; return table.concat(out) end
            if c == "\\" then
                local e = s:sub(i + 1, i + 1)
                local map = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
                if e == "u" then
                    out[#out + 1] = utf8.char(tonumber(s:sub(i + 2, i + 5), 16)); i = i + 6
                else out[#out + 1] = map[e] or e; i = i + 2 end
            else out[#out + 1] = c; i = i + 1 end
        end
    end
    function value()
        ws()
        local c = s:sub(i, i)
        if c == "{" then
            local o = { __object = true }; i = i + 1; ws()
            if s:sub(i, i) == "}" then i = i + 1; return o end
            while true do
                ws(); if s:sub(i, i) ~= '"' then err("expected a key") end
                local k = str(); ws()
                if s:sub(i, i) ~= ":" then err("expected ':'") end
                i = i + 1; o[k] = value(); ws()
                local d = s:sub(i, i); i = i + 1
                if d == "}" then return o elseif d ~= "," then err("expected ',' or '}'") end
            end
        elseif c == "[" then
            local a = {}; i = i + 1; ws()
            if s:sub(i, i) == "]" then i = i + 1; return a end
            while true do
                a[#a + 1] = value(); ws()
                local d = s:sub(i, i); i = i + 1
                if d == "]" then return a elseif d ~= "," then err("expected ',' or ']'") end
            end
        elseif c == '"' then return str()
        elseif s:sub(i, i + 3) == "true" then i = i + 4; return true
        elseif s:sub(i, i + 4) == "false" then i = i + 5; return false
        elseif s:sub(i, i + 3) == "null" then i = i + 4; return nil
        else
            local num = s:match("^-?%d+%.?%d*[eE]?[-+]?%d*", i)
            if not num or num == "" then err("unexpected '" .. c .. "'") end
            i = i + #num; return tonumber(num)
        end
    end
    local v = value(); ws()
    if i <= #s then err("trailing characters") end
    return v
end
A.json = json

---------------------------------------------------------------- keys
-- "shift+super + q" -> "SUPER + SHIFT + q"-style canonical text (modifiers in a fixed order)
function A.normalize(combo)
    local mods, key = {}, nil
    for raw in tostring(combo):gmatch("[^+]+") do
        local part = raw:match("^%s*(.-)%s*$")
        local m = MOD_ALIAS[part:upper()]
        if m then mods[m] = true elseif part ~= "" then key = part end
    end
    if not key then return nil end
    local out = {}
    for _, m in ipairs(MODS) do if mods[m] then out[#out + 1] = m end end
    out[#out + 1] = key
    return table.concat(out, " + ")
end
local function list_of(keys)
    if keys == nil then return {} end
    if type(keys) == "string" then keys = { keys } end
    local out = {}
    for _, k in ipairs(keys) do
        local n = A.normalize(k)
        if n then out[#out + 1] = n end
    end
    return out
end

---------------------------------------------------------------- define
local current_file = "?"

function A.define(spec)
    -- short form: { id, desc, keys, ... }
    spec.id   = spec.id   or spec[1]
    spec.desc = spec.desc or spec[2]
    if spec.keys == nil then spec.keys = spec[3] end
    assert(type(spec.id) == "string" and spec.id:match("^[%w_.%-]+$"),
           "action id must be letters, digits, '.', '-' or '_': " .. tostring(spec.id))
    assert(spec.desc, "action " .. spec.id .. " needs a desc")
    assert((spec.run ~= nil) ~= (spec.cmd ~= nil), "action " .. spec.id .. " needs exactly one of run / cmd")

    local cmdline
    if spec.cmd then
        cmdline = spec.cmd
        if spec.term then cmdline = TERMINAL .. " -e " .. cmdline end
        if spec.app or spec.term then cmdline = APP .. cmdline end
    end
    local a = {
        id = spec.id, group = spec.group or "Other", desc = spec.desc,
        default_keys = list_of(spec.keys), opts = spec.opts or {},
        cmd = spec.cmd, term = spec.term or false, app = spec.app or false, cmdline = cmdline,
        run = spec.run, source = spec.source or current_file, custom = spec.custom or false,
    }
    a.dispatcher = cmdline and hl.dsp.exec_cmd(cmdline) or spec.run
    if A.by_id[a.id] then   -- a later file may replace an earlier action on purpose
        for i, x in ipairs(A.list) do if x.id == a.id then A.list[i] = a end end
    else
        A.list[#A.list + 1] = a
    end
    A.by_id[a.id] = a
    return a
end

function A.group(name)
    return function(spec) spec.group = spec.group or name; return A.define(spec) end
end

-- Run an action now (from Lua, or: hyprctl eval 'Actions.run("id")')
function A.run(id)
    local a = A.by_id[id]
    if not a then return false end
    if type(a.dispatcher) == "function" then a.dispatcher() else hl.dispatch(a.dispatcher) end
    return true
end

---------------------------------------------------------------- load + apply
function A.load_dir(dir)
    dir = dir or A.DIR
    local p = io.popen('ls -1 "' .. dir .. '" 2>/dev/null')
    local names = {}
    for name in p:lines() do if name:match("%.lua$") then names[#names + 1] = name end end
    p:close()
    table.sort(names)
    for _, name in ipairs(names) do
        current_file = "actions/" .. name
        local ok, e = pcall(dofile, dir .. name)
        A.files[#A.files + 1] = current_file
        if not ok then A.errors[#A.errors + 1] = current_file .. ": " .. tostring(e) end
    end
    current_file = "?"
end

local function read_keymap()
    local f = io.open(A.KEYMAP, "r")
    if not f then return { keys = {}, actions = {} } end
    local text = f:read("a"); f:close()
    local ok, km = pcall(json.decode, text)
    if not ok or type(km) ~= "table" then
        A.errors[#A.errors + 1] = tostring(km)
        return { keys = {}, actions = {} }
    end
    km.keys, km.actions = km.keys or {}, km.actions or {}
    return km
end

function A.apply()
    local km = read_keymap()

    -- Your own command actions from keymap.json
    current_file = "keymap.json"
    for _, c in ipairs(km.actions) do
        local ok, e = pcall(A.define, { id = c.id, group = c.group or "Custom", desc = c.desc, keys = c.keys,
                                        cmd = c.cmd, term = c.term, app = c.app, custom = true })
        if not ok then A.errors[#A.errors + 1] = "keymap.json: " .. tostring(e) end
    end
    current_file = "?"

    -- Bind: keymap.json "keys" replaces an action's default keys ([] = unbound)
    local used = {}
    for _, a in ipairs(A.list) do
        local override = km.keys[a.id]
        a.keys = override and list_of(override) or a.default_keys
        a.rebound = override ~= nil
        for _, combo in ipairs(a.keys) do
            local opts = {}
            for k, v in pairs(a.opts) do opts[k] = v end
            opts.description = a.group .. " › " .. a.desc
            local ok, e = pcall(hl.bind, combo, a.dispatcher, opts)
            if not ok then A.errors[#A.errors + 1] = a.id .. " (" .. combo .. "): " .. tostring(e) end
            local slot = combo:lower()
            used[slot] = used[slot] or { combo = combo, ids = {} }
            table.insert(used[slot].ids, a.id)
        end
    end
    for _, u in pairs(used) do
        if #u.ids > 1 then A.conflicts[#A.conflicts + 1] = { combo = u.combo, ids = u.ids } end
    end
    for id in pairs(km.keys) do
        if id ~= "__object" and not A.by_id[id] then
            A.errors[#A.errors + 1] = "keymap.json: no action with id '" .. id .. "'"
        end
    end
    for _, e in ipairs(A.errors) do
        os.execute("notify-send -u critical 'Keybindings' '" .. e:gsub("'", "'\\''") .. "' &")
    end
    A.export()
end

function A.export()
    local out = {}
    for i, a in ipairs(A.list) do
        out[i] = { id = a.id, group = a.group, desc = a.desc, keys = a.keys, default_keys = a.default_keys,
                   rebound = a.rebound, custom = a.custom, source = a.source,
                   cmd = a.cmd, term = a.term, app = a.app, cmdline = a.cmdline,
                   kind = a.cmd and "command" or (type(a.run) == "function" and "lua" or "dispatcher"),
                   opts = next(a.opts) and a.opts or { __object = true } }
    end
    local f = io.open(A.EXPORT, "w")
    if not f then return end
    f:write(json.encode({ version = 1, keymap = A.KEYMAP, dir = A.DIR, files = A.files,
                          errors = A.errors, conflicts = A.conflicts, actions = out }))
    f:close()
end

A.load_dir()
A.apply()
return A

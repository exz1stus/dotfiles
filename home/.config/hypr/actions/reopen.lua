-- Reopen closed windows, like Ctrl+Shift+T in a browser.
--
--   SUPER + SHIFT + T    relaunch the most recently closed window (again for the one before)
--
-- Every window's command line is read from /proc/<pid>/cmdline when it opens, and its
-- working directory (a terminal's shell's) whenever its title changes; when it closes, both
-- go on a stack in $XDG_RUNTIME_DIR, so the stack survives config reloads but not logout.
-- It restarts the program, not its state: a browser gets a new window, a terminal a new
-- shell in the same folder. Floating dialogs whose app is still open are not recorded.
local A = Actions

local STACK = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr-closed-windows"
local MAX   = 20
local SKIP  = { "xdg%-desktop%-portal", "polkit", "hyprpolkitagent", "pinentry", "rofi", "wlogout" }

local seen = {}   -- window address -> { argv = {...}, cwd = "..." }

local function read(path)
    local f = io.open(path, "r"); if not f then return nil end
    local s = f:read("a"); f:close(); return s
end

local function readlink(path)
    local p = io.popen("readlink '" .. path .. "' 2>/dev/null"); if not p then return nil end
    local s = p:read("l"); p:close(); return s ~= "" and s or nil
end

local function argv_of(pid)
    local raw = read("/proc/" .. pid .. "/cmdline")
    if not raw or raw == "" then return nil end
    local argv = {}
    for a in raw:gmatch("([^%z]*)%z") do argv[#argv + 1] = a end
    if #argv == 0 then argv[1] = raw end
    for _, pat in ipairs(SKIP) do if argv[1]:find(pat) then return nil end end
    return argv
end

-- A terminal's folder is its shell's, not its own: prefer a child shell's cwd.
local SHELLS = { fish = true, bash = true, zsh = true, sh = true, nu = true, dash = true }
local function cwd_of(pid)
    local kids = read("/proc/" .. pid .. "/task/" .. pid .. "/children") or ""
    for child in kids:gmatch("%d+") do
        local comm = (read("/proc/" .. child .. "/comm") or ""):gsub("%s+$", "")
        if SHELLS[comm] then
            local d = readlink("/proc/" .. child .. "/cwd")
            if d then return d end
        end
    end
    return readlink("/proc/" .. pid .. "/cwd")
end

local function remember(w)
    if not w or type(w.pid) ~= "number" or w.pid <= 0 then return end
    local argv = argv_of(w.pid)
    if argv then seen[w.address] = { argv = argv, cwd = cwd_of(w.pid) } end
end

local function q(s) return "'" .. s:gsub("'", "'\\''") .. "'" end

local function load_stack()
    local t = {}
    for line in (read(STACK) or ""):gmatch("[^\n]+") do t[#t + 1] = line end
    return t
end

local function save_stack(t)
    local f = io.open(STACK, "w"); if not f then return end
    for i = math.max(1, #t - MAX + 1), #t do f:write(t[i], "\n") end
    f:close()
end

-- The shell is usually gone by the time the window closes, so keep its folder fresh:
-- fish (and most prompts) retitle the terminal on every cd.
local function refresh(w)
    local rec = w and seen[w.address]
    if rec and w.pid then rec.cwd = cwd_of(w.pid) or rec.cwd end
end

hl.on("window.open", remember)
hl.on("window.title", refresh)
hl.on("window.active", refresh)

hl.on("window.close", function(w)
    if not w then return end
    local rec = seen[w.address]
    seen[w.address] = nil
    if not rec then return end
    if w.floating then   -- a dialog of an app that keeps other windows open: skip it
        for _, o in ipairs(hl.get_windows()) do
            if o.pid == w.pid and o.address ~= w.address then return end
        end
    end
    local parts = {}
    for i, a in ipairs(rec.argv) do parts[i] = q(a) end
    local cwd = rec.cwd or os.getenv("HOME")
    local stack = load_stack()
    stack[#stack + 1] = "cd " .. q(cwd) .. " 2>/dev/null; exec " .. APP .. table.concat(parts, " ")
    save_stack(stack)
end)

-- Windows already open when the config (re)loads.
local open_now = hl.get_windows()
for i = 1, #open_now do remember(open_now[i]) end

local function reopen()
    local stack = load_stack()
    local cmd = table.remove(stack)
    if not cmd then
        hl.exec_cmd("notify-send -t 1500 'Reopen window' 'No closed windows to reopen'")
        return
    end
    save_stack(stack)
    hl.exec_cmd(cmd)
end

local def = A.group("Windows")
def{ "win.reopen", "Reopen last closed window", "SUPER + SHIFT + T", run = reopen }

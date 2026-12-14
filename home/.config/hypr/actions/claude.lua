-- Claude Code agents desktop: a hidden special workspace, like the scratchpad,
-- that holds Claude Code sessions. Toggle it from anywhere; while hidden, the
-- agents keep running.
--
--   SUPER + A            show / hide the agents desktop (opens a first agent if it's empty)
--   SUPER + CTRL + A     start another agent there
--   SUPER + SHIFT + A    move the focused window there
local A = Actions
local dsp = hl.dsp

local WS    = "claude"                 -- special:claude
local CLASS = "claude-agent"           -- window class of agent terminals
local AGENT = TERMINAL .. " --class " .. CLASS .. " --directory " .. os.getenv("HOME") .. " -e claude"

-- An agent window always lives on the agents desktop, wherever it was started from.
hl.window_rule({ name = "claude-agents", match = { class = "^" .. CLASS .. "$" }, workspace = "special:" .. WS })
-- Showing the desktop while it's empty starts the first agent.
hl.on("workspace.created", function(ws)
    if ws.name == "special:" .. WS and ws.is_empty then hl.exec_cmd(APP .. AGENT) end
end)

local def = A.group("Agents")
def{ "agent.toggle", "Toggle Claude agents desktop",     "SUPER + A",         run = dsp.workspace.toggle_special(WS) }
def{ "agent.new",    "New Claude agent",                 "SUPER + CTRL + A",  cmd = AGENT, app = true }
def{ "agent.send",   "Move window to agents desktop",    "SUPER + SHIFT + A", run = dsp.window.move({ workspace = "special:" .. WS }) }

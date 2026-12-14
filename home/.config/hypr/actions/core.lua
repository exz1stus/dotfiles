-- Built-in actions. Format and options: see conf/actions.lua.
-- To change a key, prefer `keybinds` (SUPER + /) or keymap.json: those survive edits here.
-- def{ id, description, default keys, run = dispatcher | cmd = "shell command" }
local A = Actions
local dsp = hl.dsp
local SHOT = "hyprshot -o ~/Pictures/Screenshots "
local OSD = "swayosd-client --monitor \"$(hyprctl activeworkspace -j | jq -r .monitor)\" "

---- Apps ----
local def = A.group("Apps")
def{ "app.terminal",     "Terminal (" .. TERMINAL .. ")",         "SUPER + Return", cmd = TERMINAL, app = true }
def{ "app.files",        "File manager (" .. FILE_MANAGER .. ")", "SUPER + E",      cmd = FILE_MANAGER, app = true }
def{ "app.browser",      "Browser (" .. BROWSER .. ")",           "SUPER + B",      cmd = BROWSER, app = true }
def{ "app.launcher",     "App launcher",          "SUPER + Space", cmd = LAUNCHER }
def{ "app.run",          "Run a command",         "SUPER + R",     cmd = "rofi -show run" }
def{ "app.windows",      "Window switcher",       "SUPER + Tab",   cmd = "rofi -show window" }
def{ "app.clipboard",    "Clipboard history",     "SUPER + V",
     cmd = "cliphist list | rofi -dmenu -p ' Clipboard' | cliphist decode | wl-copy" }
def{ "app.monitor",      "System monitor (btop)", { "SUPER + CTRL + Escape", "CTRL + SHIFT + Escape" }, cmd = "btop", term = true }
def{ "app.calculator",   "Calculator",            "XF86Calculator", cmd = "gnome-calculator", app = true }

---- System ----
def = A.group("System")
def{ "sys.keybinds",     "Show keybindings",      "SUPER + slash",     cmd = BIN .. "keybinds" }
def{ "sys.palette",      "Run any action (rofi)", "SUPER + SHIFT + slash", cmd = BIN .. "keybinds rofi" }
def{ "sys.notifications","Notification center",   "SUPER + N",         cmd = "swaync-client -t -sw" }
def{ "sys.network",      "Wi-Fi / network menu",  "SUPER + W",         cmd = "networkmanager_dmenu" }
def{ "sys.wallpaper",    "Random wallpaper",      "SUPER + SHIFT + W", cmd = BIN .. "wallpaper --random" }
def{ "sys.bar.restart",  "Restart waybar",        "SUPER + SHIFT + B", cmd = BIN .. "waybar-launch" }
def{ "sys.bar.next",     "Next waybar style",     "SUPER + ALT + B",   cmd = BIN .. "waybar-launch --next" }
def{ "sys.colorpicker",  "Color picker (copies hex)", "SUPER + SHIFT + C", cmd = "hyprpicker -a" }
def{ "sys.reload",       "Reload Hyprland config","SUPER + SHIFT + R", run = dsp.reload_config() }

---- Session ----
def = A.group("Session")
def{ "session.lock",     "Lock screen",           "SUPER + L",      cmd = "loginctl lock-session" }
def{ "session.power",    "Power menu",            "SUPER + Escape", cmd = "pidof wlogout || wlogout -b 5 -p layer-shell" }

---- Windows ----
def = A.group("Windows")
def{ "win.close",        "Close window",          "SUPER + Q", run = dsp.window.close() }
def{ "win.fullscreen",   "Fullscreen",            "SUPER + F", run = dsp.window.fullscreen() }
def{ "win.maximize",     "Maximize (keep bar and gaps)", "SUPER + M", run = dsp.window.fullscreen({ mode = "maximized" }) }
def{ "win.float",        "Toggle floating",       "SUPER + T", run = dsp.window.float({ action = "toggle" }) }
def{ "win.center",       "Center floating window","SUPER + C", run = dsp.window.center() }
def{ "win.pseudo",       "Pseudotile",            "SUPER + P", run = dsp.window.pseudo() }
def{ "win.split",        "Toggle split direction","SUPER + J", run = dsp.layout("togglesplit") }
def{ "win.pin",          "Pin floating window to all workspaces", "SUPER + SHIFT + P", run = dsp.window.pin() }
def{ "win.drag",         "Drag to move window",   "SUPER + mouse:272", run = dsp.window.drag(),   opts = { mouse = true } }
def{ "win.drag-resize",  "Drag to resize window", "SUPER + mouse:273", run = dsp.window.resize(), opts = { mouse = true } }

for _, d in ipairs({ { "left", "l", { "SUPER + left", "SUPER + H" } }, { "right", "r", { "SUPER + right" } },
                     { "up", "u", { "SUPER + up", "SUPER + K" } }, { "down", "d", { "SUPER + down" } } }) do
    def{ "win.focus." .. d[1], "Focus " .. d[1],       d[3], run = dsp.focus({ direction = d[1] }) }
    def{ "win.move." .. d[1],  "Move window " .. d[1], "SUPER + SHIFT + " .. d[1], run = dsp.window.move({ direction = d[2] }) }
end
for _, d in ipairs({ { "left", -40, 0, "narrower" }, { "right", 40, 0, "wider" },
                     { "up", 0, -40, "shorter" }, { "down", 0, 40, "taller" } }) do
    def{ "win.resize." .. d[4], "Resize window " .. d[4], "SUPER + CTRL + " .. d[1],
         run = dsp.window.resize({ x = d[2], y = d[3], relative = true }), opts = { repeating = true } }
end

---- Workspaces ----
def = A.group("Workspaces")
for i = 1, 10 do
    local key = tostring(i % 10)
    def{ "ws.go." .. i,   "Go to workspace " .. i,           "SUPER + " .. key,         run = dsp.focus({ workspace = i }) }
    def{ "ws.move." .. i, "Move window to workspace " .. i,  "SUPER + SHIFT + " .. key, run = dsp.window.move({ workspace = i }) }
    def{ "ws.send." .. i, "Send window to workspace " .. i .. " (stay here)", "SUPER + ALT + " .. key,
         run = dsp.window.move({ workspace = i, follow = false }) }
end
def{ "ws.next",           "Next workspace",     { "SUPER + mouse_down", "SUPER + CTRL + Right" }, run = dsp.focus({ workspace = "e+1" }) }
def{ "ws.prev",           "Previous workspace", { "SUPER + mouse_up",   "SUPER + CTRL + Left" },  run = dsp.focus({ workspace = "e-1" }) }
def{ "ws.scratchpad",     "Toggle scratchpad",          "SUPER + S",         run = dsp.workspace.toggle_special("magic") }
def{ "ws.scratchpad.send","Move window to scratchpad",  "SUPER + SHIFT + S", run = dsp.window.move({ workspace = "special:magic" }) }

---- Screenshots (saved to ~/Pictures/Screenshots and copied) ----
def = A.group("Screenshots")
def{ "shot.region",       "Screenshot region",  "Print",         cmd = SHOT .. "-m region" }
def{ "shot.screen",       "Screenshot screen",  "SHIFT + Print", cmd = SHOT .. "-m output -m active" }
def{ "shot.window",       "Screenshot window",  "SUPER + Print", cmd = SHOT .. "-m window -m active" }

---- Media and hardware keys (with on-screen popups) ----
def = A.group("Media")
local L, LR = { locked = true }, { locked = true, repeating = true }
def{ "media.volume.up",   "Volume up",          "XF86AudioRaiseVolume",  cmd = OSD .. "--output-volume raise --max-volume 120", opts = LR }
def{ "media.volume.down", "Volume down",        "XF86AudioLowerVolume",  cmd = OSD .. "--output-volume lower",       opts = LR }
def{ "media.mute",        "Mute speakers",      "XF86AudioMute",         cmd = OSD .. "--output-volume mute-toggle", opts = L }
def{ "media.mic.mute",    "Mute microphone",    "XF86AudioMicMute",      cmd = OSD .. "--input-volume mute-toggle",  opts = L }
def{ "media.bright.up",   "Brightness up",      "XF86MonBrightnessUp",   cmd = OSD .. "--brightness raise",          opts = LR }
def{ "media.bright.down", "Brightness down",    "XF86MonBrightnessDown", cmd = OSD .. "--brightness lower",          opts = LR }
def{ "media.play",        "Play / pause",       { "XF86AudioPlay", "XF86AudioPause" }, cmd = "playerctl play-pause", opts = L }
def{ "media.next",        "Next track",         "XF86AudioNext",         cmd = "playerctl next",     opts = L }
def{ "media.prev",        "Previous track",     "XF86AudioPrev",         cmd = "playerctl previous", opts = L }

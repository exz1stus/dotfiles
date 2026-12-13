-- https://wiki.hypr.land/configuring/core/binds/
-- Cheat sheet: README.md in the dotfiles repo
local M = "SUPER"
local function b(keys, action, opts) hl.bind(M .. " + " .. keys, action, opts) end
local exec = hl.dsp.exec_cmd

---- Apps ----
b("Return",      exec(APP .. TERMINAL))
b("E",           exec(APP .. FILE_MANAGER))
b("B",           exec(APP .. BROWSER))
b("Space",       exec(LAUNCHER))                                       -- app launcher
b("R",           exec("rofi -show run"))                               -- run a command
b("Tab",         exec("rofi -show window"))                            -- window switcher
b("V",           exec("cliphist list | rofi -dmenu -p ' Clipboard' | cliphist decode | wl-copy"))
b("N",           exec("swaync-client -t -sw"))                         -- notification center
b("W",           exec("networkmanager_dmenu"))                         -- wifi / network menu
b("SHIFT + W",   exec(BIN .. "wallpaper --random"))
b("SHIFT + B",   exec(BIN .. "waybar-launch"))                         -- restart bar
b("ALT + B",     exec(BIN .. "waybar-launch --next"))                  -- next bar style
b("CTRL + Escape", exec(APP .. TERMINAL .. " -e btop"))
hl.bind("CTRL + SHIFT + Escape", exec(APP .. TERMINAL .. " -e btop"))

---- Session ----
b("L",           exec("loginctl lock-session"))                        -- lock (hyprlock via hypridle)
b("Escape",      exec("pidof wlogout || wlogout -b 5 -p layer-shell")) -- power menu
b("SHIFT + R",   hl.dsp.reload_config())

---- Windows ----
b("Q",           hl.dsp.window.close())
b("F",           hl.dsp.window.fullscreen())
b("M",           hl.dsp.window.fullscreen({ mode = "maximized" }))     -- keep bar + gaps
b("T",           hl.dsp.window.float({ action = "toggle" }))
b("C",           hl.dsp.window.center())
b("P",           hl.dsp.window.pseudo())
b("J",           hl.dsp.layout("togglesplit"))
b("SHIFT + P",   hl.dsp.window.pin())                                  -- floating window on all workspaces

-- Focus (arrows or vim keys h/k/l; j is togglesplit)
for key, dir in pairs({ left = "left", right = "right", up = "up", down = "down",
                        H = "left", L = "right", K = "up" }) do
    if key ~= "L" then b(key, hl.dsp.focus({ direction = dir })) end   -- SUPER+L is lock
end
-- Move window
for key, dir in pairs({ left = "l", right = "r", up = "u", down = "d" }) do
    b("SHIFT + " .. key, hl.dsp.window.move({ direction = dir }))
end
-- Resize window
for key, d in pairs({ left = { -40, 0 }, right = { 40, 0 }, up = { 0, -40 }, down = { 0, 40 } }) do
    b("CTRL + " .. key, hl.dsp.window.resize({ x = d[1], y = d[2], relative = true }), { repeating = true })
end

-- Mouse: SUPER + left drag = move, SUPER + right drag = resize
b("mouse:272", hl.dsp.window.drag(),   { mouse = true })
b("mouse:273", hl.dsp.window.resize(), { mouse = true })

---- Workspaces ----
for i = 1, 10 do
    local key = i % 10
    b(key,               hl.dsp.focus({ workspace = i }))
    b("SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
    b("ALT + " .. key,   hl.dsp.window.move({ workspace = i, follow = false }))  -- send silently
end
b("mouse_down",   hl.dsp.focus({ workspace = "e+1" }))
b("mouse_up",     hl.dsp.focus({ workspace = "e-1" }))
b("CTRL + Right", hl.dsp.focus({ workspace = "e+1" }))
b("CTRL + Left",  hl.dsp.focus({ workspace = "e-1" }))

-- Scratchpad
b("S",         hl.dsp.workspace.toggle_special("magic"))
b("SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

---- Screenshots (saved to ~/Pictures/Screenshots and copied) ----
hl.bind("Print",              exec("hyprshot -m region -o ~/Pictures/Screenshots"))
hl.bind("SHIFT + Print",      exec("hyprshot -m output -m active -o ~/Pictures/Screenshots"))
b("Print",                    exec("hyprshot -m window -m active -o ~/Pictures/Screenshots"))
b("SHIFT + C",                exec("hyprpicker -a"))                   -- color picker

---- Hardware keys (with on-screen popups) ----
local osd = "swayosd-client --monitor \"$(hyprctl activeworkspace -j | jq -r .monitor)\" "
hl.bind("XF86AudioRaiseVolume",  exec(osd .. "--output-volume raise --max-volume 120"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  exec(osd .. "--output-volume lower"),       { locked = true, repeating = true })
hl.bind("XF86AudioMute",         exec(osd .. "--output-volume mute-toggle"), { locked = true })
hl.bind("XF86AudioMicMute",      exec(osd .. "--input-volume mute-toggle"),  { locked = true })
hl.bind("XF86MonBrightnessUp",   exec(osd .. "--brightness raise"),          { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", exec(osd .. "--brightness lower"),          { locked = true, repeating = true })
hl.bind("XF86AudioPlay",  exec("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", exec("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext",  exec("playerctl next"),       { locked = true })
hl.bind("XF86AudioPrev",  exec("playerctl previous"),   { locked = true })
hl.bind("XF86Calculator", exec(APP .. "gnome-calculator"))

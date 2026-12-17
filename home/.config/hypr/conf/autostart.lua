-- Runs once at login (not on config reload).
-- Environment variables live in ~/.config/uwsm/env (session is managed by uwsm).
-- hyprpolkitagent runs as a systemd user service (enabled by install.sh).

hl.on("hyprland.start", function()
    hl.exec_cmd("xhost +SI:localuser:root")                 -- let root GUI apps (cachyos-hello, gparted) open
    hl.exec_cmd(APP .. "awww-daemon")                       -- wallpaper daemon
    hl.exec_cmd(BIN .. "wallpaper")                         -- restore last wallpaper
    hl.exec_cmd(BIN .. "waybar-launch")                     -- bar (preset remembered)
    hl.exec_cmd(APP .. "swaync")                            -- notifications + control center
    hl.exec_cmd(APP .. "swayosd-server")                    -- volume / brightness popups
    hl.exec_cmd(APP .. "hypridle")                          -- idle: dim, lock, screen off, suspend
    hl.exec_cmd(APP .. "nm-applet --indicator")             -- network tray menu
    hl.exec_cmd(APP .. "blueman-applet")                    -- bluetooth tray menu
    hl.exec_cmd(APP .. "wl-paste --type text  --watch cliphist store")
    hl.exec_cmd(APP .. "wl-paste --type image --watch cliphist store")
    hl.exec_cmd(APP .. BIN .. "companion")                  -- voice companion (scripts/companion.sh)
end)

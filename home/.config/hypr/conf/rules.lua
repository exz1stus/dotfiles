-- https://wiki.hypr.land/configuring/core/rules/

-- Ignore apps asking to maximize themselves, and to be focused (misc.focus_on_activate),
-- except the tray apps: clicking their tray icon switches to the workspace they're on
local tray_apps = "^(org\\.telegram\\.desktop|discord|steam)$"
hl.window_rule({ name = "suppress-events", match = { class = "negative:" .. tray_apps },
                 suppress_event = "maximize activatefocus" })
hl.window_rule({ name = "suppress-maximize", match = { class = tray_apps }, suppress_event = "maximize" })

-- XWayland drag fix (upstream default)
hl.window_rule({
    name  = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})

-- XWayland menus/tooltips (Chrome runs on X11, see chrome-flags.conf) are floating windows
-- with no class and no title. They draw their own rounded shape and shadow in a transparent
-- margin; Hyprland's blur, shadow and rounding turned that margin into a grey box.
hl.window_rule({
    name  = "xwayland-popups-clean",
    match = { class = "^$", title = "^$", xwayland = true, float = true },
    no_shadow = true, no_blur = true, rounding = 0,
})

-- Same for the file picker opened from an X11 app (Chrome): it runs on XWayland then, and
-- GTK's shadow margin showed up as a second background and border around the dialog.
hl.window_rule({
    name  = "xwayland-file-picker-clean",
    match = { class = "^[Xx]dg-desktop-portal-gtk$", xwayland = true },
    no_shadow = true, no_blur = true, rounding = 0, border_size = 0, opacity = "1.0 override 1.0 override",
})

-- Small utility windows float, centered
local floaters = "^(org.pulseaudio.pavucontrol|pavucontrol|blueman-manager|.blueman-manager-wrapped|nm-connection-editor"
              .. "|org.gnome.Calculator|gnome-calculator|qt6ct|nwg-look|xdg-desktop-portal-gtk|hyprland-share-picker"
              .. "|hyprpolkitagent|org.hyprland.polkitagent|com.github.hluk.copyq)$"
hl.window_rule({ name = "float-utils", match = { class = floaters }, float = true, center = true,
                 size = { "monitor_w*0.45", "monitor_h*0.55" } })
-- File pickers / dialogs
hl.window_rule({ name = "float-dialogs",
                 match = { title = "^(Open File.*|Save File.*|Save As.*|Open Folder.*|File Upload.*|Select.*|Choose.*)$" },
                 float = true, center = true })

-- Keybindings viewer (~/.local/bin/keybinds)
hl.window_rule({ name = "keybinds", match = { class = "^keybinds$" }, float = true, center = true,
                 size = { "monitor_w*0.78", "monitor_h*0.86" } })

-- Media opened from the file manager, floating and centered on top; Escape closes it.
-- Video/audio: media-preview.desktop -> mpv, app-id media-preview (mpv/preview-input.conf)
-- Pictures: qView (Escape set by scripts/qview.sh)
hl.window_rule({ name = "media-preview", match = { class = "^(media-preview|qview|com\\.interversehq\\.qView)$" },
                 float = true, center = true, opaque = true })

-- Picture-in-Picture
hl.window_rule({
    name  = "pip",
    match = { title = "^([Pp]icture[-\\s]?[Ii]n[-\\s]?[Pp]icture)(.*)$" },
    float = true, pin = true, keep_aspect_ratio = true,
    size  = { "monitor_w*0.25", "monitor_h*0.25" },
})

-- Games: no transparency, allow tearing-free fullscreen
hl.window_rule({ name = "games-opaque", match = { class = "^(steam_app_.*|gamescope)$" }, opaque = true })
-- Video: no transparency, and no VRR (misc.vrr = 2 is for games): toggling it on fullscreen and
-- following a 24-60 fps video makes DP-1 blink. Chrome's class is "Google-chrome" on X11.
hl.window_rule({ name = "video-fullscreen", match = { class = "^(mpv|vlc|firefox|[Gg]oogle-chrome)$" },
                 opaque = true, no_vrr = true })

-- Blur behind the bar, launcher, notifications and power menu
for _, ns in ipairs({ "waybar", "rofi", "swaync-control-center", "swaync-notification-window", "logout_dialog", "swayosd" }) do
    hl.layer_rule({ name = "blur-" .. ns, match = { namespace = "^" .. ns .. "$" }, blur = true, ignore_alpha = 0.3 })
end

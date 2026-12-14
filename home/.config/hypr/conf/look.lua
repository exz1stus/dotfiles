-- https://wiki.hypr.land/configuring/core/config-options/
hl.config({
    general = {
        gaps_in     = 4,
        gaps_out    = 10,
        border_size = 2,
        col = {
            active_border   = { colors = { C.mauve, C.blue }, angle = 45 },
            inactive_border = C.surface0,
        },
        resize_on_border = true,
        layout = "dwindle",
    },
    decoration = {
        rounding         = 12,
        rounding_power   = 2,
        active_opacity   = 1.0,
        inactive_opacity = 0.92,
        shadow = { enabled = true, range = 12, render_power = 3, color = 0x661a1a1a },
        blur   = { enabled = true, size = 6, passes = 3, vibrancy = 0.17, popups = true },
    },
    animations = { enabled = true },
    dwindle = { preserve_split = true },
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
        -- wake the screen on any mouse movement or key press
        mouse_move_enables_dpms = true,
        key_press_enables_dpms  = true,
        vrr = 2,                       -- adaptive sync only in fullscreen (games)
        enable_swallow = true,         -- terminal hides while a GUI app it launched is open
        swallow_regex  = "^(kitty)$",
        -- apps asking for focus (tray click etc.) jump to their workspace;
        -- limited to the tray apps by the "suppress-events" rule in rules.lua
        focus_on_activate = true,
    },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    xwayland  = { force_zero_scaling = true },
})

-- Animations (upstream defaults, slightly snappier)
hl.curve("easeOutQuint", { type = "bezier", points = { {0.23, 1}, {0.32, 1} } })
hl.curve("linear",       { type = "bezier", points = { {0, 0},    {1, 1}    } })
hl.curve("almostLinear", { type = "bezier", points = { {0.5, 0.5},{0.75, 1} } })
hl.curve("quick",        { type = "bezier", points = { {0.15, 0}, {0.1, 1}  } })
hl.curve("easy",         { type = "spring", mass = 1, stiffness = 238.1191, damping = 24.21279333 })

hl.animation({ leaf = "global",        enabled = true, speed = 10,  bezier = "default" })
hl.animation({ leaf = "border",        enabled = true, speed = 5.4, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true, speed = 4.8, spring = "easy" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 4.1, spring = "easy",   style = "popin 87%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.5, bezier = "linear", style = "popin 87%" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3,   bezier = "quick" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 4,   bezier = "easeOutQuint", style = "slide" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 1.5, bezier = "linear",       style = "fade" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 3,   bezier = "easeOutQuint", style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3, bezier = "easeOutQuint", style = "slidevert" })

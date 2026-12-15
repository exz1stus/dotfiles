-- https://wiki.hypr.land/configuring/core/config-options/#input
hl.config({
    input = {
        -- English + Ukrainian; Alt+Shift cycles layouts (shown by hyprland/language in waybar)
        kb_layout    = "us,ua",
        kb_options   = "grp:alt_shift_toggle",
        follow_mouse = 1,
        sensitivity  = 0,
        accel_profile = "flat",
        touchpad = {
            natural_scroll = true,
            disable_while_typing = true,
            tap_to_click = true,
        },
    },
})

-- Touchpad gestures
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

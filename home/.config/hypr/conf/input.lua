-- https://wiki.hypr.land/configuring/core/config-options/#input
hl.config({
    input = {
        -- Add more layouts like:  kb_layout = "us,pl,ua", kb_options = "grp:alt_shift_toggle"
        kb_layout    = "us",
        kb_options   = "",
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

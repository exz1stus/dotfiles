-- https://wiki.hypr.land/configuring/core/config-options/#input
hl.config({
    input = {
        -- Alt+Shift flips us <-> ua only (actions/keyboard.lua, ~/.local/bin/kb-layout);
        -- all four are in the waybar language menu. Order = index for `hyprctl switchxkblayout`.
        kb_layout    = "us,ua,ru,pl",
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

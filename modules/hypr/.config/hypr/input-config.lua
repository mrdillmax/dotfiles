-- input-config.lua — the default input block.

-- Loaded from hyprland.lua through load_section(). The per-host overrides in
-- ~/.config/hypr/input.lua load after this file and win over these defaults.

return function()
    hl.config({
        input = {
            kb_layout  = "us,ua",
            kb_variant = "",
            kb_model   = "",
            kb_options = "grp:caps_toggle,compose:ralt",
            kb_rules   = "",

            -- How cursor movement affects window focus (input:follow_mouse):
            --   0 = off: cursor movement never changes focus.
            --   1 = always: the window under the cursor gets focus.
            --   2 = detached: cursor focus is detached; clicking a window moves
            --       keyboard focus to it.
            --   3 = separate: cursor focus is fully separate; clicking does not
            --       move keyboard focus.
            follow_mouse = 1,

            sensitivity = -0.3,
        },
    })
end

-- look-and-feel.lua — gaps, borders, blur, curves, animations, dwindle and misc.

-- Loaded from hyprland.lua through load_section(); the palette arrives in
-- the context table.

return function(ctx)
    local colors = ctx.colors

-- --- LOOK AND FEEL ---------------------------------------------------------


    hl.config({
        general = {
            gaps_in     = 5,
            gaps_out    = 5,
            border_size = 2,

            col = {
                active_border   =  colors.primary,
                inactive_border = colors.outline_variant,
            },

            resize_on_border = false,
            allow_tearing = false,
            layout = "dwindle",
        },

        -- A key press or mouse move must wake the panel after DPMS-off; without
        -- these, unlocking a locked screen can leave a black display until the
        -- idle timeout fires again. Both options live under misc, not general.
        misc = {
            key_press_enables_dpms = true,
            mouse_move_enables_dpms = true,
        },

        decoration = {
            rounding       = 10,
            rounding_power = 2,

            active_opacity   = 1.0,
            inactive_opacity = 1.0,

            shadow = {
                enabled      = true,
                range        = 4,
                render_power = 3,
                color        = colors.shadow,
            },

            blur = {
                enabled   = true,
                size      = 1,
                passes    = 4,
                vibrancy  = 0.1696,
            },
        },

        animations = {
            enabled = true,
        },
    })

    hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })
    hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1}    } })
    hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}       } })
    hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1}    } })
    hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}     } })
    hl.curve("easeInQuad",     { type = "bezier", points = { {0.55, 0.085},{0.68, 0.53} } })
    hl.curve("overshoot",      { type = "bezier", points = { {0.5, 0.9},   {0.1, 1.1}   } })

    hl.curve("easy",           { type = "spring", mass = 1, stiffness = 238.1191, dampening = 24.21279333 })
    hl.curve("windowMove",     { type = "spring", mass = 1, stiffness = 180,    dampening = 28 })

    hl.animation({ leaf = "global",        enabled = true,  speed = 10,   bezier = "default" })
    hl.animation({ leaf = "border",        enabled = true,  speed = 5.39, bezier = "easeOutQuint" })
    hl.animation({ leaf = "windows",       enabled = true,  speed = 4.79, spring = "easy" })
    hl.animation({ leaf = "windowsIn",     enabled = true,  speed = 4.1,  spring = "easy",         style = "slide" })
    hl.animation({ leaf = "windowsOut",    enabled = true,  speed = 1.49, bezier = "linear",       style = "slide" })
    hl.animation({ leaf = "fadeIn",        enabled = true,  speed = 1.73, bezier = "almostLinear" })
    hl.animation({ leaf = "fadeOut",       enabled = true,  speed = 1.46, bezier = "almostLinear" })
    hl.animation({ leaf = "fade",          enabled = true,  speed = 3.03, bezier = "quick" })
    hl.animation({ leaf = "layers",        enabled = true,  speed = 3.81, bezier = "easeOutQuint" })
    hl.animation({ leaf = "layersIn",      enabled = true,  speed = 4,    bezier = "easeOutQuint", style = "fade" })
    hl.animation({ leaf = "layersOut",     enabled = true,  speed = 1.5,  bezier = "linear",       style = "fade" })
    hl.animation({ leaf = "fadeLayersIn",  enabled = true,  speed = 1.79, bezier = "almostLinear" })
    hl.animation({ leaf = "fadeLayersOut", enabled = true,  speed = 1.39, bezier = "almostLinear" })
    hl.animation({ leaf = "workspaces",    enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
    hl.animation({ leaf = "workspacesIn",  enabled = true,  speed = 1.21, bezier = "almostLinear", style = "fade" })
    hl.animation({ leaf = "workspacesOut", enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
    hl.animation({ leaf = "zoomFactor",    enabled = true,  speed = 7,    bezier = "quick" })

    -- Additional animation nodes per Hyprland wiki animation tree.
    hl.animation({ leaf = "windowsMove",       enabled = true,  speed = 5,    spring = "windowMove" })
    hl.animation({ leaf = "fadeSwitch",        enabled = true,  speed = 2.5,  bezier = "overshoot" })
    hl.animation({ leaf = "fadeDim",           enabled = true,  speed = 3,    bezier = "easeInQuad" })
    hl.animation({ leaf = "fadePopups",        enabled = true,  speed = 2,    bezier = "quick" })
    hl.animation({ leaf = "specialWorkspace",  enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
    hl.animation({ leaf = "specialWorkspaceIn", enabled = true, speed = 1.21, bezier = "almostLinear", style = "fade" })
    hl.animation({ leaf = "specialWorkspaceOut",enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })
    hl.animation({ leaf = "borderangle",       enabled = true,  speed = 10,   bezier = "linear" })
    hl.animation({ leaf = "shadowangle",       enabled = true,  speed = 10,   bezier = "linear" })
    hl.animation({ leaf = "glowangle",         enabled = true,  speed = 10,   bezier = "linear" })
    hl.animation({ leaf = "monitorAdded",      enabled = true,  speed = 3,    bezier = "easeOutQuint" })

    hl.config({
        dwindle = {
            preserve_split = true,
        },
    })


-- --- MISC ------------------------------------------------------------------


    hl.config({
        misc = {
            force_default_wallpaper  = 1,
            disable_hyprland_logo    = true,
            disable_splash_rendering = true
        },
    })
end

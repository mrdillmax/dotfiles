-- binds.lua — keybindings and the cursor zoom helper.

-- Loaded from hyprland.lua through load_section(); the modifier and the
-- command variables arrive in the context table.

return function(ctx)
    local mainMod     = ctx.mainMod
    local terminal    = ctx.terminal
    local fileManager = ctx.fileManager
    local dmenu       = ctx.dmenu
    local menu        = ctx.menu
    local powermenu   = ctx.powermenu
    local history     = ctx.history
    local picker      = ctx.picker
    local calc        = ctx.calc
    local procsmng    = ctx.procsmng

-- --- KEYBINDINGS -----------------------------------------------------------


    hl.bind(mainMod .. " + C", hl.dsp.exec_cmd(calc))
    hl.bind(mainMod .. " + T", hl.dsp.exec_cmd(terminal))
    hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
    hl.bind(mainMod .. " + SHIFT + Escape", hl.dsp.exec_cmd(procsmng))

    hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(dmenu))
    hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd(menu))
    -- theme-menu is optional; the bind does nothing when it is not installed.
    hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd("theme-menu.sh"))
    -- binds-cheatsheet is optional; same rule.
    hl.bind(mainMod .. " + SHIFT + K", hl.dsp.exec_cmd("binds-cheatsheet.sh --rofi"))
    -- gamemode is optional; toggles animations, blur, shadows and rounding.
    hl.bind(mainMod .. " + SHIFT + G", hl.dsp.exec_cmd("gamemode.sh toggle"))
    -- idle is optional; this does nothing when the module is not installed.
    hl.bind(mainMod .. " + SHIFT + I", hl.dsp.exec_cmd("idle-tune.sh toggle"))
    -- monitor-profiles is optional; re-applies the dock layout on demand.
    hl.bind(mainMod .. " + SHIFT + M", hl.dsp.exec_cmd("monitor-profiles.sh apply"))

    -- autostart is optional; toggles login applications in a small menu.
    hl.bind(mainMod .. " + SHIFT + A", hl.dsp.exec_cmd("autostart.sh pick"))

    hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("clipboard-menu.sh"))
    -- Secondary clipboard buffer: copy the selection into the slot / paste
    -- the slot back (Ctrl+V is not paste in terminals).
    hl.bind(mainMod .. " + CTRL + C", hl.dsp.exec_cmd("secondary-clipboard.sh copy"))
    hl.bind(mainMod .. " + CTRL + V", hl.dsp.exec_cmd("secondary-clipboard.sh paste"))
    hl.bind(mainMod .. " + Escape", hl.dsp.exec_cmd(powermenu))
    hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("lock-screen.sh"))
    hl.bind(mainMod .. " + H", hl.dsp.exec_cmd(history))
    hl.bind(mainMod .. " + P", hl.dsp.exec_cmd(picker))

    hl.bind(mainMod .. " + SHIFT  + S", hl.dsp.exec_cmd('GRIMBLAST_EDITOR="swappy -f" grimblast --freeze edit area'))
    hl.bind(mainMod .. " + S", hl.dsp.exec_cmd("grimblast --freeze copy area"))

    hl.bind(mainMod .. " + Q", hl.dsp.window.close())
    hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.exec_cmd("hyprctl kill"), { dont_inhibit = true })
    hl.bind(mainMod .. " + Z", hl.dsp.window.float({ action = "toggle" }))
    hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))
    hl.bind(mainMod .. " + SHIFT  + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
    hl.bind(mainMod .. "  + F", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }))

    hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
    hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
    hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
    hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

    -- Keyboard resize and move of the active window. Resize steps by a fixed
    -- pixel delta and repeats while held; move shifts the window in the layout.
    hl.bind(mainMod .. " + SHIFT + left",  hl.dsp.window.resize({ x = -50, y = 0,   relative = true }), { repeating = true })
    hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.resize({ x = 50,  y = 0,   relative = true }), { repeating = true })
    hl.bind(mainMod .. " + SHIFT + up",    hl.dsp.window.resize({ x = 0,   y = -50, relative = true }), { repeating = true })
    hl.bind(mainMod .. " + SHIFT + down",  hl.dsp.window.resize({ x = 0,   y = 50,  relative = true }), { repeating = true })

    hl.bind(mainMod .. " + ALT + left",  hl.dsp.window.move({ direction = "left" }))
    hl.bind(mainMod .. " + ALT + right", hl.dsp.window.move({ direction = "right" }))
    hl.bind(mainMod .. " + ALT + up",    hl.dsp.window.move({ direction = "up" }))
    hl.bind(mainMod .. " + ALT + down",  hl.dsp.window.move({ direction = "down" }))

    hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
    hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

    hl.bind("SUPER + Y", hl.dsp.workspace.toggle_special("cam"))

    hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
    hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })


-- --- CURSOR ZOOM -----------------------------------------------------------
    -- Full-screen magnifier like Windows Magnifier: the whole screen zooms around
    -- the cursor. SUPER+Z is float toggle, so zoom lives on SUPER+SHIFT+Z and
    -- SUPER+SHIFT+scroll; the wheel steps the factor between MIN_ZOOM and
    -- MAX_ZOOM. The keypad is not assumed: many laptops do not have one.

    local MIN_ZOOM           = 1
    local MAX_ZOOM           = 3
    local ZOOM_TOGGLE_FACTOR = 1.5
    local ZOOM_STEP          = 0.5

    -- With a delta, step the factor; without one, Z toggles the zoom off
    -- (back to MIN_ZOOM) or on.
    local function zoom(delta)
        local current = tonumber(hl.get_config("cursor.zoom_factor")) or MIN_ZOOM
        if delta then
            current = current + delta
        elseif current ~= MIN_ZOOM then
            current = MIN_ZOOM
        else
            current = ZOOM_TOGGLE_FACTOR
        end
        current = math.max(MIN_ZOOM, math.min(MAX_ZOOM, current))
        hl.config({ cursor = { zoom_factor = current } })
    end

    hl.bind(mainMod .. " + SHIFT + Z",         function() zoom() end)
    hl.bind(mainMod .. " + SHIFT + mouse_up",   function() zoom(ZOOM_STEP) end)
    hl.bind(mainMod .. " + SHIFT + mouse_down", function() zoom(-ZOOM_STEP) end)
end

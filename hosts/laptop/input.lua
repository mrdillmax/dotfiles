-- Per-host input overrides for laptops, loaded from hyprland.lua.
-- The mouse tuner (mouse-tune.sh) can add touchpad settings here.

-- Gesture commands. This file is a dofile'd chunk, so hyprland.lua's
-- terminal local is not visible here; the value is repeated and
-- tests/configs.sh fails when the two copies drift apart.
local terminal = "kitty"

-- Three-finger horizontal swipe switches workspaces.
hl.config({
    gestures = {
        workspace_swipe_distance = 300,
        workspace_swipe_cancel_ratio = 0.5,
        workspace_swipe_min_speed_to_force = 5,
    },
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace",
})

-- Four-finger horizontal swipe moves the active window to the next or previous
-- workspace without following it. Accumulate the delta so a short accidental
-- swipe does not move anything.
local four_finger_x = 0
hl.gesture({
    fingers = 4,
    direction = "horizontal",
    action = {
        start = function()
            four_finger_x = 0
        end,
        update = function(e)
            four_finger_x = four_finger_x + e.delta.x
        end,
        finish = function(e)
            if e.cancelled then return end
            local target
            if four_finger_x < -120 then
                target = "e+1"
            elseif four_finger_x > 120 then
                target = "e-1"
            else
                return
            end
            hl.dispatch(hl.dsp.window.move({ workspace = target }))
        end,
    },
})

-- Pinch-to-zoom: cursor zoom on pinch in/out.
-- live mode updates zoom continuously during the pinch, anchored to cursor.
hl.gesture({
    fingers = 2,
    direction = "pinch",
    action = "cursor_zoom",
    zoom_level = "1",
    mode = "live",
})

-- Three-finger down closes the active window.
hl.gesture({
    fingers = 3,
    direction = "down",
    action = "close",
})

-- Four-finger down toggles fullscreen (maximized mode).
hl.gesture({
    fingers = 4,
    direction = "down",
    action = "fullscreen",
    mode = "maximize",
})

-- Four-finger up opens the terminal.
hl.gesture({
    fingers = 4,
    direction = "up",
    action = function()
        hl.exec_cmd(terminal)
    end,
})

-- BEGIN mouse-tune.sh managed block (edits inside are overwritten on save)
hl.config({
    input = {
        sensitivity = 0.0,
        touchpad = {
            natural_scroll = true,
            tap_to_click = true,
            disable_while_typing = true,
        },
    },
})
-- END mouse-tune.sh managed block

-- Per-host input overrides, loaded from hyprland.lua via pcall(dofile, ...).
-- The mouse tuner (mouse-tune.sh) writes this file after confirmation.
-- Example two-monitor preset ("dill-desktop"): global pointer sensitivity.

-- BEGIN mouse-tune.sh managed block (edits inside are overwritten on save)
hl.config({
    input = {
        follow_mouse = 1,
        sensitivity = -0.3,
    },
})
-- END mouse-tune.sh managed block

-- hypr-float.lua — Windows-like float mode rule, toggled by hypr-float.sh.
--
-- Registered from hyprland.lua before the main window rules, so the later
-- anonymous rules (mpv/imv, dialogs) still win per effect. The match
-- excludes mpv/imv (their own rules own those windows) and empty classes
-- (Xwayland drag proxies). Windows mapped while the rule is enabled get
-- the float defaults: 600x400, centered, no border. They keep the
-- workspace they were created on, and maximize stays separate from
-- fullscreen (no effect here touches either).
--
-- The rule starts disabled: hypr-float.sh on enables it, off disables it.
-- The handle lives in a global because `hyprctl eval` shares this Lua
-- state and only globals survive between evals. A config reload re-runs
-- this file and resets the rule to disabled while the helper's state file
-- still says on; run `hypr-float.sh on` again (or restart) to resync --
-- `on` preserves the captured values and converts newly mapped windows.

HYPR_FLOAT_RULE = hl.window_rule({
    name  = "hypr-float-all",
    match = { class = "negative:^(mpv|imv|)$" },
    -- The helper owns the on/off state; start out of float mode.
    enabled = false,

    float       = true,
    center      = true,
    size        = "600 400",
    border_size = 0,
})

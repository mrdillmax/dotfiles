-- hypr-float.lua — Windows-like float mode rule, toggled by hypr-float.sh,
-- plus the SUPER+X minimize/restore on a single special:minimized workspace.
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
-- still says on; `hypr-float.sh on` (or `toggle` — its live rule check
-- takes the enable path) resyncs in one action, preserving the captured
-- values and converting newly mapped windows.
--
-- Minimize (081): SUPER+X tags the focused window `minimized` and moves
-- it to special:minimized with follow = false; pressing it again restores
-- the most recently minimized window back to the workspace it was
-- minimized from and clears its tags (the official wiki snippet pattern:
-- window.tag / window.move / window.clear_tags). The minimize stack is a
-- global for the same reason as the rule handle, and a config reload
-- resets it like the rule: windows left on special:minimized then need
-- hl.dsp.workspace.toggle_special("minimized") and a manual move back.
--
-- Every action here is a no-op while float mode is off (the rule is not
-- enabled), so the keybind stays inert until hypr-float.sh on. The
-- handlers only build dispatchers — no subprocesses, nothing blocking.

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

local MINIMIZE_TAG = "minimized"
local MINIMIZE_WS  = "special:minimized"

-- Stack of { address, workspace } entries, most recently minimized last;
-- `workspace` is the id of the workspace the window was minimized from.
HYPR_FLOAT_MINIMIZED = {}

-- Float mode is on when the helper enabled the rule (the rule itself
-- starts disabled; hypr-float.sh owns the state).
local function float_mode_on()
    return HYPR_FLOAT_RULE ~= nil and HYPR_FLOAT_RULE:is_enabled()
end

local function in_stack(address)
    for _, entry in ipairs(HYPR_FLOAT_MINIMIZED) do
        if entry.address == address then
            return true
        end
    end
    return false
end

local function find_window(address)
    for _, w in ipairs(hl.get_windows()) do
        if w.address == address then
            return w
        end
    end
    return nil
end

-- Move a window back to the workspace it was minimized from and clear its
-- tags. Returns false when the window closed while minimized.
local function restore_entry(entry)
    local w = find_window(entry.address)
    if not w then
        return false
    end
    hl.dispatch(hl.dsp.window.move({ window = w, workspace = entry.workspace }))
    hl.dispatch(hl.dsp.window.clear_tags({ window = w }))
    return true
end

-- Restore the most recently minimized window, skipping entries whose
-- window is gone. Returns true when one was restored.
local function restore_last()
    while #HYPR_FLOAT_MINIMIZED > 0 do
        local entry = table.remove(HYPR_FLOAT_MINIMIZED)
        if restore_entry(entry) then
            return true
        end
    end
    return false
end

-- Minimize a window: tag it and move it to special:minimized. A window
-- already on a special workspace (cam, minimized) has no origin workspace
-- to return to and is skipped, as is a window that is already minimized.
local function minimize_window(w)
    if not w or in_stack(w.address) then
        return false
    end
    local ws = w.workspace
    if not ws or ws.special or not ws.id then
        return false
    end
    table.insert(HYPR_FLOAT_MINIMIZED, { address = w.address, workspace = ws.id })
    hl.dispatch(hl.dsp.window.tag({ window = w, tag = MINIMIZE_TAG }))
    hl.dispatch(hl.dsp.window.move({ window = w, workspace = MINIMIZE_WS, follow = false }))
    return true
end

local function minimize_focused()
    return minimize_window(hl.get_active_window())
end

-- SUPER+X: restore the focused window when it is minimized, otherwise the
-- most recently minimized one; with an empty stack, minimize the focused
-- window.
local function minimize_toggle()
    if not float_mode_on() then
        return
    end
    local w = hl.get_active_window()
    if w then
        for i = #HYPR_FLOAT_MINIMIZED, 1, -1 do
            if HYPR_FLOAT_MINIMIZED[i].address == w.address then
                local entry = table.remove(HYPR_FLOAT_MINIMIZED, i)
                -- Restore failed only if the window vanished in between;
                -- fall through and restore another minimized window.
                if restore_entry(entry) then
                    return
                end
            end
        end
    end
    if #HYPR_FLOAT_MINIMIZED > 0 then
        restore_last()
        return
    end
    minimize_focused()
end

-- Globals for the titlebar/taskbar (082/083): minimize the focused window,
-- or the window a selector names (the per-window titlebar bars pass their
-- own "address:0x..." selector), and restore the most recently minimized
-- one, independent of the toggle. They stack several windows; the SUPER+X
-- toggle alone restores before it minimizes again.
HYPR_FLOAT_MINIMIZE = function(selector)
    if float_mode_on() then
        local w = selector and hl.get_window(selector) or hl.get_active_window()
        minimize_window(w)
    end
end

HYPR_FLOAT_RESTORE = function()
    if float_mode_on() then
        restore_last()
    end
end

hl.bind("SUPER + X", minimize_toggle)

-- workspaces.lua — workspace switching binds.

-- Loaded from hyprland.lua through load_section(); the modifier and the
-- per-monitor workspace ranges arrive in the context table.

return function(ctx)
    local mainMod  = ctx.mainMod
    local monitors = ctx.monitors

-- --- SWITCH WORKSPACES -----------------------------------------------------
-- lib/monitors.sh splits the 12 bindable keys (1-9, 0, minus, equal) across
-- the monitors: floor(12/N) slots each, remainder to the first monitors
-- (2 -> 6+6, 3 -> 4, 4 -> 3, 1 -> 12). The ranges live in monitors.lua.
-- Two variants (mutually exclusive, chosen by the plugin symlink's presence):
--   A) split-monitor-workspaces plugin — remaps the same ranges per monitor
--      (contiguous layouts only: the plugin's base index sums the preceding
--      counts, so it cannot honour a gap; see the guard below)
--   B) native dispatcher — monitors.lua pins each workspace to its monitor
-- The plugin is detected by requiring it: Hyprland adds the config dir to
-- package.path, so the symlink at ~/.config/hypr/plugins/split-monitor-workspaces
-- resolves as "plugins.split-monitor-workspaces". Detection must not use
-- os.execute: Hyprland embeds Lua 5.5, where it returns no bare exit status,
-- and its child reaping makes every os.execute call fail inside the compositor.
-- Both variants use absolute workspace targets, so one bind loop serves both.

    -- Per-monitor ranges from monitors.lua; a missing or malformed file falls
    -- back to one 12-slot range.
    local ws_keys = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "minus", "equal" }
    local mon_ranges = {}
    for _, mon in ipairs(monitors) do
        if type(mon.ws_first) ~= "number" or type(mon.ws_count) ~= "number"
            or mon.ws_first < 1 or mon.ws_count < 1 then
            mon_ranges = {}
            break
        end
        table.insert(mon_ranges, { name = mon.name, first = mon.ws_first, count = mon.ws_count })
    end
    if #mon_ranges == 0 then
        mon_ranges = { { first = 1, count = #ws_keys } }
    end

    -- The plugin derives each monitor's base index as the sum of the counts
    -- of the monitors before it (helpers.calc_base_index), so it can only
    -- represent layouts contiguous from 1. A gap (e.g. 1-3 + 7-12) would be
    -- closed by the plugin (4-9 on the second monitor) while monitors.lua
    -- pins the real ranges, and the two disagree. On gapped layouts stay on
    -- variant B: the plugin keeps no state before setup(), so simply not
    -- setting it up leaves monitors.lua's rules and the absolute bind
    -- targets below governing the ranges.
    local contiguous = mon_ranges[1].first == 1
    if contiguous then
        for i = 2, #mon_ranges do
            if mon_ranges[i].first ~= mon_ranges[i - 1].first + mon_ranges[i - 1].count then
                contiguous = false
                break
            end
        end
    end

    local smw_ok, smw = false, nil
    if contiguous then
        smw_ok, smw = pcall(require, "plugins.split-monitor-workspaces")
    end

    if smw_ok then
        -- --- Variant A: split-monitor-workspaces plugin -------------------------
        -- Align the plugin's per-monitor ranges with monitors.lua (same order,
        -- same counts) so its workspace names, rules and hotplug remapping match.
        local setup = {}
        if mon_ranges[1].name then
            local priority, max_ws = {}, {}
            for _, range in ipairs(mon_ranges) do
                table.insert(priority, range.name)
                max_ws[range.name] = range.count
            end
            setup.monitor_priority = priority
            setup.max_workspaces = max_ws
        end
        smw.setup(setup)
    else
        -- --- Variant B: native dispatcher ----------------------------------------
        -- monitors.lua already pins every workspace range to its monitor.
    end

    -- One bind loop for both variants: absolute targets. The plugin names its
    -- workspaces with the same absolute numbers (base index per monitor), the
    -- native variant relies on the monitors.lua rules.
    local key_idx = 1
    for _, range in ipairs(mon_ranges) do
        for ws = range.first, range.first + range.count - 1 do
            if key_idx > #ws_keys then break end
            local key = ws_keys[key_idx]
            hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = ws }), { dont_inhibit = true })
            hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = ws }))
            key_idx = key_idx + 1
        end
    end
end

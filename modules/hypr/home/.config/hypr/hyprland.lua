-- Hyprland — compositor, binds and window rules.
--
-- The palette comes from colors.lua (matugen). Host-specific monitors come
-- from monitors.lua. Optional modules are probed at startup, so a missing
-- helper never breaks the session.

-- --- MONITORS --------------------------------------------------------------

local HOME = os.getenv("HOME")

-- Rendered by install.sh from hosts/<host>/monitors.conf.sh. The generated
-- file calls hl.monitor()/hl.workspace_rule() and returns a list of monitors.
local monitors = {}
local monitors_ok = pcall(function()
    monitors = dofile(HOME .. "/.config/hypr/monitors.lua")
end)

if not monitors_ok or type(monitors) ~= "table" or #monitors == 0 then
    -- Safe fallback: let Hyprland choose preferred mode for every output.
    hl.monitor({
        output   = "",
        mode     = "preferred",
        position = "auto",
        scale    = "auto",
    })
    monitors = {}
end


-- --- VAR -------------------------------------------------------------------


local colors_ok, colors = pcall(require, "colors")
if not colors_ok then
    -- matugen has not been run yet: neutral fallback palette.
    colors = {
        primary           = "0xff82d5c9",
        outline_variant   = "0xff3f4947",
        shadow            = "0xff000000",
    }
end

local terminal    = "kitty"
local fileManager = "dolphin"
local dmenu       = "rofi -show drun"
local menu        = "rofi -show run"
local powermenu   = os.getenv("HOME") .. "/.local/bin/powermenu.sh"
local history     = os.getenv("HOME") .. "/.local/bin/dunst-history.sh"
local picker      = "hyprpicker -a"
local calc        = "qalculate-gtk"
local procsmng    = "kitty btop"


local mainMod     = "SUPER"

-- Optional: the control-center module renders this bind and its launcher.
pcall(dofile, HOME .. "/.config/hypr/control-center.lua")
-- Optional: these modules add their binds only when installed.
pcall(dofile, HOME .. "/.config/hypr/osd.lua")
pcall(dofile, HOME .. "/.config/hypr/nightlight.lua")
pcall(dofile, HOME .. "/.config/hypr/recorder.lua")
pcall(dofile, HOME .. "/.config/hypr/emoji.lua")
-- Optional: hypr-float.lua registers its named window rule before the main
-- rules below, so app-specific rules still override it per effect.
pcall(dofile, HOME .. "/.config/hypr/hypr-float.lua")
-- Optional: greeter.lua locks the session at startup when enabled.
pcall(dofile, HOME .. "/.config/hypr/greeter.lua")



-- --- AUTOSTART -------------------------------------------------------------


hl.on("hyprland.start", function()
    -- Starts the entries enabled in ~/.local/state/dotfiles/autostart.tsv.
    -- Manage them with: autostart.sh list|enable|disable|pick
    hl.exec_cmd("command -v autostart.sh >/dev/null && autostart.sh run")
end)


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


-- --- INPUT -----------------------------------------------------------------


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

-- Per-host overrides written by the interactive mouse tuner.
pcall(dofile, HOME .. "/.config/hypr/input.lua")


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

-- Lid switch: disable the internal panel only when another monitor is active,
-- otherwise suspend. Opening the lid always restores the internal panel.
hl.bind("switch:on:Lid Switch", hl.dsp.exec_cmd("lid-handler.sh closed"))
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("lid-handler.sh open"))

hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("clipboard-menu.sh"))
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


-- --- SWITCH WORKSPACES -----------------------------------------------------
-- lib/monitors.sh splits the 12 bindable keys (1-9, 0, minus, equal) across
-- the monitors: floor(12/N) slots each, remainder to the first monitors
-- (2 -> 6+6, 3 -> 4, 4 -> 3, 1 -> 12). The ranges live in monitors.lua.
-- Two variants (mutually exclusive, chosen at install time):
--   A) split-monitor-workspaces plugin — remaps the same ranges per monitor
--   B) native dispatcher — monitors.lua pins each workspace to its monitor
-- The plugin is detected by the symlink at ~/.config/hypr/plugins/split-monitor-workspaces.
-- Both variants use absolute workspace targets, so one bind loop serves both.

local plugin_dir = HOME .. "/.config/hypr/plugins/split-monitor-workspaces"
local use_plugin = (os.execute('test -d "' .. plugin_dir .. '" && echo 1') == 0)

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

if use_plugin then
    -- --- Variant A: split-monitor-workspaces plugin -------------------------
    -- Align the plugin's per-monitor ranges with monitors.lua (same order,
    -- same counts) so its workspace names, rules and hotplug remapping match.
    package.path = package.path .. ";./?.lua;./?/init.lua"
    local smw = require("plugins.split-monitor-workspaces")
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


-- --- WINDOWS AND WORKSPACES ------------------------------------------------

-- Optional per-host workspace targets (see hosts/<host>/monitors.conf.sh)
local app_ws = monitors.app_workspaces or {}

local function app_workspace(key, single_fallback, multi_fallback)
    local value = app_ws[key]
    if type(value) == "number" and value > 0 then
        return value
    end
    -- Without a host preset, pick by the number of configured monitors.
    -- The fallbacks mirror lib/monitors.sh defaults: single monitor 6/7,
    -- two monitors 8/9 (second monitor's slots 2 and 3).
    local count = 0
    for _ in ipairs(monitors) do
        count = count + 1
    end
    return count > 1 and multi_fallback or single_fallback
end


-- Hyprland emits maximize events that make some games flicker; drop them.
local suppressMaximizeRule = hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})

-- Xwayland drag proxies have no class or title; keep them out of focus.
hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

-- imv is a quick image viewer; float it instead of claiming a workspace.
hl.window_rule({
    match = { class = "imv" },
    float = true,
})

-- mpv floats so a video does not rearrange the workspace layout.
hl.window_rule({
    match = { class = "mpv" },
    float = true,
})

-- Obsidian reopens on its own workspace so notes are always in the same place.
hl.window_rule({
    match = { class = ".*[Oo]bsidian.*" },
    workspace = tostring(app_workspace("obsidian", 7, 9)) .. " silent",
})

-- Vesktop reopens on a fixed workspace so chats stay in one place.
hl.window_rule({
    match = { class = ".*[Vv]esktop.*" },
    workspace = tostring(app_workspace("vesktop", 6, 8)) .. " silent",
})

-- iriun turns a phone into a webcam; keep the preview on a special workspace.
hl.window_rule({
    match = { class = "^iriunwebcam$" },
    workspace = "special:cam silent",
})

-- Steam dialogs float; the main Steam window still tiles normally.
hl.window_rule({
    match = {
        class = "steam",
        title = "negative:^Steam$",
    },
    float = true,
})

-- Qalculate is a small calculator and works best as a floating window.
hl.window_rule({
    match = {
        class = "qalculate-gtk",
        title = "Qalculate!",
    },
    float = true,
})

-- ProtonPlus manages Proton-GE/Wine-GE builds; floating keeps its wizard in
-- place instead of tiling across the workspace.
hl.window_rule({
    match = { class = "^(protonplus|com\\.vysp3r\\.ProtonPlus)$" },
    float = true,
})

-- GTK file dialogs from portals must float centered above the application.
hl.window_rule({
    match = {
        class = "xdg-desktop-portal-gtk",
    },
    float = true,
    center = true,
})

-- Screen/window share picker from xdg-desktop-portal-hyprland floats centered.
hl.window_rule({
    match = {
        class = "hyprland-share-picker",
    },
    float = true,
    center = true,
})

-- Protontricks is a one-shot dialog and should not tile.
hl.window_rule({
    match = {
        class = "zenity",
        title = "Protontricks",
    },
    float = true,
})

-- qBittorrent dialogs float; the main window keeps tiling.
hl.window_rule({
    match = {
        class = "org.qbittorrent.qBittorrent",
        title = "negative:^qBittorrent v[0-9.]+",
    },
    float = true,
})

-- ProtonUp-qt is a small utility window.
hl.window_rule({
    match = {
        class = "net.davidotek.pupgui2",
    },
    float = true,
    size = {800, 600},
})

-- The remove-tools confirmation is tiny; give it the exact size it expects.
hl.window_rule({
    match = {
        class = "net.davidotek.pupgui2",
        title = "negative:Remove compatibility tools?",
    },
    float = true,
    size = {376, 101},

})

-- Zoom's annotation toolbar belongs on the camera workspace.
hl.window_rule({
    match = {
        class = "zoom",
        title = "annotate_toolbar",
    },
    workspace = "special:cam silent",
})

-- Control center helpers run in floating terminals so fzf, nmcli and the
-- package tools do not take over a workspace.
hl.window_rule({
    name = "dotfiles-control-center-float",
    match = { class = "^dotfiles-control-center$" },
    float = true,
    center = true,
    size = { 860, 560 },
})

-- Volume control floats above the focused window.
hl.window_rule({
    name = "audio-mixer-float",
    match = { class = "^(hyprpwcenter|pavucontrol|org.pulseaudio.pavucontrol)$" },
    float = true,
    center = true,
    size = { 900, 600 },
})

-- nwg-look is a settings window and stays floating.
hl.window_rule({
    name = "nwg-look-float",
    match = { class = "^nwg-look$" },
    float = true,
    center = true,
    size = { 760, 700 },
})

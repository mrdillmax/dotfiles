-- Hyprland — config orchestration.
--
-- This file probes the host (monitors, palette), loads the optional-module
-- snippets and calls the section files with the values they need; the
-- sections themselves live in sibling files. Optional modules are probed at
-- startup, so a missing helper never breaks the session.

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
-- Optional: lid.lua (lid module) adds the lid-switch binds; the module is
-- laptop-only, so desktop hosts never load it.
pcall(dofile, HOME .. "/.config/hypr/lid.lua")
-- Optional: hypr-float.lua registers its named window rule before
-- window-rules.lua loads, so the app-specific rules there still override
-- it per effect.
pcall(dofile, HOME .. "/.config/hypr/hypr-float.lua")
-- Optional: greeter.lua locks the session at startup when enabled.
pcall(dofile, HOME .. "/.config/hypr/greeter.lua")


-- Core sections below live in sibling files. A section file returns a function
-- and gets only the values it needs, so the files share no chunk locals.
local function load_section(name, ctx)
    dofile(HOME .. "/.config/hypr/" .. name .. ".lua")(ctx)
end


-- --- AUTOSTART -------------------------------------------------------------

-- The hyprland.start hook lives in autostart.lua.
load_section("autostart")


-- --- LOOK AND FEEL ---------------------------------------------------------

-- Colors, gaps, decoration, curves, animations, dwindle and misc live in
-- look-and-feel.lua.
load_section("look-and-feel", { colors = colors })


-- --- INPUT -----------------------------------------------------------------

-- The default input block lives in input-config.lua.
load_section("input-config")

-- Per-host overrides written by the interactive mouse tuner. They load after
-- the defaults and win.
pcall(dofile, HOME .. "/.config/hypr/input.lua")


-- --- KEYBINDINGS -----------------------------------------------------------

-- Keybindings and the cursor zoom helper live in binds.lua; the modifier and
-- the command variables travel in the context table.
load_section("binds", {
    mainMod     = mainMod,
    terminal    = terminal,
    fileManager = fileManager,
    dmenu       = dmenu,
    menu        = menu,
    powermenu   = powermenu,
    history     = history,
    picker      = picker,
    calc        = calc,
    procsmng    = procsmng,
})


-- --- SWITCH WORKSPACES -----------------------------------------------------

-- The workspace switching binds live in workspaces.lua; the modifier and the
-- per-monitor workspace ranges travel in the context table.
load_section("workspaces", { mainMod = mainMod, monitors = monitors })


-- --- WINDOWS AND WORKSPACES ------------------------------------------------

-- The window rules live in window-rules.lua; the monitor list (with the
-- optional app_workspaces presets) travels in the context table.
load_section("window-rules", { monitors = monitors })

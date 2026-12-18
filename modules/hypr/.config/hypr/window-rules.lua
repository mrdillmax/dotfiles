-- window-rules.lua — window rules: app float defaults and workspace targets.

-- Loaded from hyprland.lua through load_section(); the monitor list (with
-- the optional app_workspaces presets) arrives in the context table.

return function(ctx)
    local monitors = ctx.monitors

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
        match = { class = "^(pavucontrol|org.pulseaudio.pavucontrol)$" },
        float = true,
        center = true,
        size = { 1000, 700 },
    })

    -- nwg-look is a settings window and stays floating.
    hl.window_rule({
        name = "nwg-look-float",
        match = { class = "^nwg-look$" },
        float = true,
        center = true,
        size = { 760, 700 },
    })
end

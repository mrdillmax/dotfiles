-- autostart.lua — the hyprland.start hook that runs the enabled entries.

-- Loaded from hyprland.lua through load_section(); needs no context values.

return function()
    -- Starts the entries enabled in ~/.local/state/dotfiles/autostart.tsv.
    -- Manage them with: autostart.sh list|enable|disable|pick
    hl.on("hyprland.start", function()
        hl.exec_cmd("command -v autostart.sh >/dev/null && autostart.sh run")
    end)
end

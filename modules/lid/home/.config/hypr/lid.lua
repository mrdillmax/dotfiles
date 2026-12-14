-- Optional: lid switch safety (lid module; laptop hosts only).
-- Disable the internal panel only when another monitor is active, otherwise
-- suspend. Opening the lid always restores the internal panel.
-- Control-center toggle: dotfiles/lid-feature.conf in the state dir with
-- ENABLED=0 skips these binds while the file stays linked (absent = enabled).
-- Not lid.conf: lid-handler.sh rewrites that file as saved-panel state.
local state = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
local conf = io.open(state .. "/dotfiles/lid-feature.conf")
if conf then
    local body = conf:read("a")
    conf:close()
    if body and (body:match("^ENABLED=0") or body:match("\nENABLED=0")) then
        return
    end
end

hl.bind("switch:on:Lid Switch", hl.dsp.exec_cmd("lid-handler.sh closed"))
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("lid-handler.sh open"))

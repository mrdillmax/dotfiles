-- Optional: screen recording toggle.
-- Control-center toggle: dotfiles/recorder.conf in the state dir with
-- ENABLED=0 skips this bind while the file stays linked (absent = enabled).
local state = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
local conf = io.open(state .. "/dotfiles/recorder.conf")
if conf then
    local body = conf:read("a")
    conf:close()
    if body and (body:match("^ENABLED=0") or body:match("\nENABLED=0")) then
        return
    end
end

hl.bind("SUPER + ALT + R", hl.dsp.exec_cmd("record.sh toggle"))

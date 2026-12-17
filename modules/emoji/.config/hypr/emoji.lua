-- Optional: emoji picker, types into the focused window.
-- Control-center toggle: dotfiles/emoji.conf in the state dir with ENABLED=0
-- skips this bind while the file stays linked (absent file = enabled).
local state = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
local conf = io.open(state .. "/dotfiles/emoji.conf")
if conf then
    local body = conf:read("a")
    conf:close()
    if body and (body:match("^ENABLED=0") or body:match("\nENABLED=0")) then
        return
    end
end

hl.bind("SUPER + period", hl.dsp.exec_cmd("rofimoji --action type --prompt 'Emoji '"))

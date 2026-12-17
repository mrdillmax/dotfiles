-- Optional: swayosd volume, microphone and brightness overlay.
-- Control-center toggle: dotfiles/osd.conf in the state dir with ENABLED=0
-- skips these binds while the file stays linked (absent file = enabled).
local state = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
local conf = io.open(state .. "/dotfiles/osd.conf")
if conf then
    local body = conf:read("a")
    conf:close()
    if body and (body:match("^ENABLED=0") or body:match("\nENABLED=0")) then
        return
    end
end

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("swayosd-client --output-volume raise"), { repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("swayosd-client --output-volume lower"), { repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("swayosd-client --output-volume mute-toggle"))
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("swayosd-client --input-volume mute-toggle"))
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightness-adjust.sh up --osd"), { repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightness-adjust.sh down --osd"), { repeating = true })

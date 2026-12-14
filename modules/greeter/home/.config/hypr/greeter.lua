-- Optional: lock the session at startup, before the desktop is usable.
-- Control-center toggle: dotfiles/greeter.conf in the state dir with
-- ENABLED=0 skips the startup lock while the file stays linked (absent =
-- enabled). The guard runs at Hyprland start, so a toggle takes effect at
-- the next login.
local state = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
local conf = io.open(state .. "/dotfiles/greeter.conf")
if conf then
    local body = conf:read("a")
    conf:close()
    if body and (body:match("^ENABLED=0") or body:match("\nENABLED=0")) then
        -- autostart.sh waits for the marker: drop a stale one, or the
        -- desktop would wait for a lock that never appears.
        os.remove((os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/dotfiles-greeter.lock")
        return
    end
end

local runtime = os.getenv("XDG_RUNTIME_DIR") or "/tmp"
local marker_path = runtime .. "/dotfiles-greeter.lock"
-- Clear any stale marker from a previous crashed session.
os.remove(marker_path)
-- Write the marker so autostart.sh knows to wait for unlock.
local marker = io.open(marker_path, "w")
if marker then
    marker:write("1\n")
    marker:close()
end
hl.on("hyprland.start", function()
    hl.exec_cmd("bash -c 'greeter.sh'")
end)

#!/usr/bin/env bash
# `--add` must write valid Lua into the file that owns the binds (binds.lua):
# `--` comments and the new bind inside the binds section, not into
# hyprland.lua and not after the window rules.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/modules/binds-cheatsheet/.local/bin/binds-cheatsheet.sh"
HYPR_SOURCE="$ROOT/modules/hypr/.config/hypr/hyprland.lua"
BINDS_SOURCE="$ROOT/modules/hypr/.config/hypr/binds.lua"
WORKSPACES_SOURCE="$ROOT/modules/hypr/.config/hypr/workspaces.lua"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/.config/hypr"
cp "$HYPR_SOURCE" "$work/.config/hypr/hyprland.lua"
cp "$BINDS_SOURCE" "$work/.config/hypr/binds.lua"
cp "$WORKSPACES_SOURCE" "$work/.config/hypr/workspaces.lua"
HOME="$work"
export HOME

binds="$work/.config/hypr/binds.lua"
last_bind_before="$(grep -n 'hl\.bind(' "$binds" | tail -n1 | cut -d: -f1)"

if add_out="$("$SCRIPT" --add "SHIFT + X" "notify-send hello" 2>"$work/err")"; then
    pass "add exits successfully"
else
    fail "add failed: $(cat "$work/err")"
fi

if [[ $add_out == "$binds:"* ]]; then
    pass "add writes into the bind file, not hyprland.lua"
else
    fail "add reported ${add_out:-nothing}, expected $binds:<line>"
fi

new_line="$(grep -n 'hl\.bind(mainMod .. " + SHIFT + X"' "$binds" | cut -d: -f1)"
if [[ -n $new_line && $new_line == "$((last_bind_before + 2))" ]]; then
    pass "bind lands right after the last existing bind"
else
    fail "bind at ${new_line:-nowhere}, expected $((last_bind_before + 2))"
fi

# The repo binds.lua keeps its binds inside the returned function; the
# inserted comment and bind must carry the same indentation.
if [[ $(sed -n "$((last_bind_before + 1))p" "$binds") == '    -- Added by binds-cheatsheet on '* ]]; then
    pass "comment uses Lua syntax at the bind's indentation"
else
    fail "comment is not a Lua comment: $(sed -n "$((last_bind_before + 1))p" "$binds")"
fi
if [[ $(sed -n "$((last_bind_before + 2))p" "$binds") == '    hl.bind(mainMod .. " + SHIFT + X"'* ]]; then
    pass "new bind carries the binds section indentation"
else
    fail "new bind is not indented like the section: $(sed -n "$((last_bind_before + 2))p" "$binds")"
fi

if grep -q '^#' "$binds"; then
    fail "file contains '#' comments, which Lua rejects"
else
    pass "no '#' comments in the bind file"
fi

if cmp -s "$work/.config/hypr/hyprland.lua" "$HYPR_SOURCE"; then
    pass "hyprland.lua untouched by --add"
else
    fail "--add wrote into hyprland.lua"
fi

if "$SCRIPT" --add "SHIFT + X" "true" >/dev/null 2>"$work/err2"; then
    fail "duplicate bind was accepted"
else
    pass "duplicate bind is rejected"
fi

if [[ $(grep -c 'Added by binds-cheatsheet' "$binds") == 1 ]]; then
    pass "rejected duplicate did not write"
else
    fail "a rejected duplicate still wrote to the file"
fi

# --delete in default mode removes the bind from the file that owns it.
if "$SCRIPT" --delete "SUPER + SHIFT + X" >/dev/null 2>"$work/delerr"; then
    del_msg="$(cat "$work/delerr")"
    if [[ $del_msg != *"from $binds "* ]]; then
        fail "--delete removed the bind from the wrong file: $del_msg"
    elif grep -q 'SHIFT + X' "$binds"; then
        fail "--delete left the bind in the bind file"
    elif grep -q 'Added by binds-cheatsheet' "$binds"; then
        fail "--delete left the Added-by comment behind"
    else
        pass "--delete removes the bind and its comment from the bind file"
    fi
else
    fail "--delete failed: $(cat "$work/delerr")"
fi

if command -v luac >/dev/null 2>&1; then
    if luac -p "$binds" 2>/dev/null && luac -p "$work/.config/hypr/hyprland.lua" 2>/dev/null; then
        pass "configs are valid Lua after the add/delete round trip"
    else
        fail "luac rejected the config"
    fi
fi

# The bind section file and the optional module files next to the main config
# are part of the cheatsheet.
printf 'hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("swayosd-client --output-volume raise"))\n' \
    >"$work/.config/hypr/osd.lua"
json="$(HOME="$work" "$SCRIPT" --json)"
if [[ $json == *XF86AudioRaiseVolume* ]]; then
    pass "binds from optional module files are listed"
else
    fail "optional module binds are missing from the cheatsheet"
fi

# binds.lua carries no local command values: they resolve through the VAR
# section hyprland.lua still owns.
if [[ $json == *'"keybind":"SUPER + C","action":"exec: qalculate-gtk"'* ]]; then
    pass "binds.lua command vars resolve through the main config"
else
    fail "binds.lua command vars did not resolve"
fi

# The workspace loop binds live in workspaces.lua; the cheatsheet must find
# them there.
if [[ $json == *'"keybind":"SUPER + <dynamic>"'* ]]; then
    pass "workspace loop binds in workspaces.lua are listed"
else
    fail "workspaces.lua workspace binds are missing from the cheatsheet"
fi

# --file narrows the scan to one file: the dynamic binds drop out.
file_out="$(HOME="$work" "$SCRIPT" --file "$binds" --plain)"
if [[ $file_out == *'<dynamic>'* ]]; then
    fail "--file did not narrow the scan to one file"
else
    pass "--file narrows the scan to one file"
fi

# --file on a section file resolves its command vars through the default main
# config (they arrive from hyprland.lua's context table), so the action names
# the command instead of the variable.
file_json="$(HOME="$work" "$SCRIPT" --file "$binds" --json)"
if [[ $file_json == *'"keybind":"SUPER + C","action":"exec: qalculate-gtk"'* ]]; then
    pass "--file resolves section-file command vars via the main config"
else
    fail "--file did not resolve command vars: $file_json"
fi

# --broken on a section file must not report the unresolved var name as a
# missing command (exit code is not the point: optional commands may be
# absent in the test environment).
file_broken="$(HOME="$work" "$SCRIPT" --file "$binds" --broken 2>&1)" || true
if [[ $file_broken == *'calc not found'* ]]; then
    fail "--file --broken flagged the unresolved var name: $file_broken"
else
    pass "--file --broken does not flag the unresolved var name"
fi

# The --file target's own definitions win over the main config's values.
cfg_ownvar="$work/ownvar.lua"
printf 'local calc = "own-calc"\n' >"$cfg_ownvar"
printf 'hl.bind(mainMod .. " + C", hl.dsp.exec_cmd(calc))\n' >>"$cfg_ownvar"
if ownvar_out="$(HOME="$work" "$SCRIPT" --file "$cfg_ownvar" --plain)"; then
    if [[ $ownvar_out == *'exec: own-calc'* ]]; then
        pass "the parsed file's own var value wins over the main config"
    else
        fail "own var value did not win: $ownvar_out"
    fi
else
    fail "--file on a var-owning config failed"
fi

# The zoom helper bind is a Lua function, not a dispatcher; it still needs a
# readable action instead of the "dynamic workspace bind" fallback.
if [[ $json == *'"keybind":"SUPER + SHIFT + Z","action":"cursor zoom"'* ]]; then
    pass "zoom toggle is labelled as cursor zoom"
else
    fail "zoom toggle action is missing or unreadable"
fi
if [[ $json == *'"keybind":"SUPER + SHIFT + mouse_up","action":"cursor zoom in"'* ]]; then
    pass "zoom in is labelled as cursor zoom in"
else
    fail "zoom in action is missing or unreadable"
fi
if [[ $json == *'"keybind":"SUPER + SHIFT + mouse_down","action":"cursor zoom out"'* ]]; then
    pass "zoom out is labelled as cursor zoom out"
else
    fail "zoom out action is missing or unreadable"
fi

# --- hyprKCS-style features: --broken, --delete, --free-keys, conflict info ---

work2="$(mktemp -d)"
trap 'rm -rf "$work" "$work2"' EXIT
cfg2="$work2/hyprland.lua"
cat >"$cfg2" <<'EOF'
local mainMod = "SUPER"
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("kitty"))
hl.bind(mainMod .. " + SHIFT + X", hl.dsp.exec_cmd("no-such-cmd-xyz"))
hl.bind(mainMod .. " + a", hl.dsp.exec_cmd("true"))
hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd("qutebrowser"))
hl.bind(mainMod .. " + F1", hl.dsp.focus({workspace = 1}))
EOF

# --broken: missing command is reported, exit 1
if "$SCRIPT" --file "$cfg2" --broken >"$work2/broken" 2>&1; then
    fail "--broken accepted a missing command"
else
    if grep -q 'no-such-cmd-xyz not found' "$work2/broken"; then
        pass "--broken reports the missing command"
    else
        fail "--broken output lacks the missing command: $(cat "$work2/broken")"
    fi
fi

# --broken: healthy config passes with a message
cfg_ok="$work2/ok.lua"
printf 'hl.bind("SUPER + T", hl.dsp.exec_cmd("true"))\n' >"$cfg_ok"
if out="$("$SCRIPT" --file "$cfg_ok" --broken 2>&1)"; then
    if [[ $out == 'No broken keybinds.' ]]; then
        pass "--broken passes a healthy config"
    else
        fail "--broken healthy output: $out"
    fi
else
    fail "--broken rejected a healthy config"
fi

# JSON carries the broken flag
json2="$("$SCRIPT" --file "$cfg2" --json)"
if [[ $json2 == *'"keybind":"SUPER + SHIFT + X","action":"exec: no-such-cmd-xyz","dynamic":false,"broken":true'* ]]; then
    pass "JSON marks the broken bind"
else
    fail "JSON broken flag missing: $json2"
fi

# plain output carries the warning marker
if [[ $("$SCRIPT" --file "$cfg2" --plain) == *'no-such-cmd-xyz ⚠'* ]]; then
    pass "plain table marks the broken bind"
else
    fail "plain table lacks the warning marker"
fi

# --add conflict shows the existing action
if err="$("$SCRIPT" --file "$cfg2" --add "a" "notify-send hi" 2>&1)"; then
    fail "--add accepted a conflicting bind"
else
    if [[ $err == *'SUPER + a -> exec: true'* ]]; then
        pass "--add conflict names the existing action"
    else
        fail "--add conflict lacks the existing action: $err"
    fi
fi

# --delete removes the bind and its Added-by comment together
printf -- '-- Added by binds-cheatsheet\nhl.bind(mainMod .. " + Y", hl.dsp.exec_cmd("ranger"))\n' \
    >>"$cfg2"
if "$SCRIPT" --file "$cfg2" --delete "SUPER + Y" >/dev/null 2>"$work2/delerr"; then
    if grep -q 'ranger' "$cfg2"; then
        fail "--delete left the bind in the config"
    elif grep -q 'Added by binds-cheatsheet' "$cfg2"; then
        fail "--delete left the Added-by comment behind"
    else
        pass "--delete removes bind and its comment"
    fi
else
    fail "--delete failed: $(cat "$work2/delerr")"
fi

# --delete refuses an unknown bind
if "$SCRIPT" --file "$cfg2" --delete "SUPER + Z" >/dev/null 2>&1; then
    fail "--delete accepted an unknown bind"
else
    pass "--delete refuses an unknown bind"
fi

# --delete refuses a dynamic bind (created by a loop, not a single line)
cfg_dyn="$work2/dyn.lua"
cat >"$cfg_dyn" <<'EOF'
for ws = 1, 5 do
    hl.bind("SUPER + " .. ws, hl.dsp.focus({workspace = ws}))
end
EOF
if "$SCRIPT" --file "$cfg_dyn" --delete "SUPER + <dynamic>" >/dev/null 2>&1; then
    fail "--delete accepted a dynamic bind"
else
    pass "--delete refuses a dynamic bind"
fi

# --delete writes from the bind's own source file
mkdir -p "$work2/.config/hypr"
cp "$cfg2" "$work2/.config/hypr/hyprland.lua"
printf 'hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"))\n' \
    >"$work2/.config/hypr/osd.lua"
if HOME="$work2" "$SCRIPT" --delete "XF86AudioPlay" >/dev/null 2>&1; then
    if grep -q playerctl "$work2/.config/hypr/osd.lua"; then
        fail "--delete left the bind in the module file"
    else
        pass "--delete edits the bind's own source file"
    fi
else
    fail "--delete on a module-file bind failed"
fi

# --free-keys excludes used combos case-insensitively: the config binds
# lowercase "a" and uppercase "Q"; both must be absent from the free list.
free_out="$("$SCRIPT" --file "$cfg2" --free-keys)"
if grep -q 'SUPER + F1$' <<<"$free_out"; then
    fail "--free-keys listed a used SUPER + F1"
else
    pass "--free-keys excludes used combos"
fi
if grep -q 'SUPER + a$' <<<"$free_out"; then
    fail "--free-keys listed a used SUPER + a"
else
    pass "--free-keys excludes the exact-case combo"
fi
if grep -q 'SUPER + q$' <<<"$free_out"; then
    fail "--free-keys matched case-sensitively (SUPER + Q bound, q still free)"
else
    pass "--free-keys match is case-insensitive"
fi
if grep -q 'SUPER + SHIFT + z$' <<<"$free_out"; then
    pass "--free-keys lists free SHIFT combos"
else
    fail "--free-keys missing a free SHIFT combo"
fi

# --add keeps a symlinked config a symlink and updates the target
work3="$(mktemp -d)"
work4="$(mktemp -d)"
work5="$(mktemp -d)"
trap 'rm -rf "$work" "$work2" "$work3" "$work4" "$work5"' EXIT
mkdir -p "$work3/.config/hypr"
real="$work3/real.lua"
printf 'local mainMod = "SUPER"\nhl.bind(mainMod .. " + T", hl.dsp.exec_cmd("kitty"))\n' >"$real"
ln -s "$real" "$work3/.config/hypr/hyprland.lua"
if HOME="$work3" "$SCRIPT" --add "SHIFT + Q" "notify-send hi" >/dev/null 2>&1; then
    if [[ -L $work3/.config/hypr/hyprland.lua ]]; then
        pass "--add keeps the config a symlink"
    else
        fail "--add replaced the symlink with a regular file"
    fi
    if grep -q 'SHIFT + Q' "$real"; then
        pass "--add wrote through the symlink to the target"
    else
        fail "--add did not update the symlink target"
    fi
else
    fail "--add on a symlinked config failed"
fi

# A section file without binds must not become the --add target: appending
# after its "end" would not compile. Ownership passes to the next section
# file that carries binds.
mkdir -p "$work4/.config/hypr"
cp "$HYPR_SOURCE" "$work4/.config/hypr/hyprland.lua"
cp "$WORKSPACES_SOURCE" "$work4/.config/hypr/workspaces.lua"
printf 'return function(ctx)\nend\n' >"$work4/.config/hypr/binds.lua"
ws4="$work4/.config/hypr/workspaces.lua"
# All workspace binds are generated in the switching loop; the insertion
# must clear the loop's closing "end" — the last "end" at the loop's own
# (4-space) indentation, below the loop body.
ws4_loop_end="$(grep -n '^    end$' "$ws4" | tail -n1 | cut -d: -f1)"
[[ $ws4_loop_end =~ ^[0-9]+$ ]] || fail "could not locate the workspace loop end in the fixture"
if out4="$(HOME="$work4" "$SCRIPT" --add "SHIFT + X" "true" 2>"$work4/err")"; then
    if [[ $out4 == "$ws4:"* ]]; then
        pass "--add skips a bind file without binds"
    else
        fail "--add targeted ${out4:-nothing} for an empty bind file"
    fi
    # The fallback bind must land outside the workspace loop: after its
    # closing end, at the section's function-body indentation, with only
    # the function's closing end following.
    ws4_bind="$(grep -n 'hl\.bind(mainMod .. " + SHIFT + X"' "$ws4" | cut -d: -f1)"
    if [[ $ws4_bind =~ ^[0-9]+$ && $ws4_bind -gt $ws4_loop_end ]]; then
        pass "fallback bind lands after the workspace loop"
    else
        fail "fallback bind at ${ws4_bind:-nowhere}, loop ends at ${ws4_loop_end:-unknown}"
    fi
    if [[ $(sed -n "${ws4_bind:-1}p" "$ws4") == '    hl.bind(mainMod .. " + SHIFT + X"'* ]]; then
        pass "fallback bind uses the section's function indentation"
    else
        fail "fallback bind is not indented like the section: $(sed -n "${ws4_bind:-1}p" "$ws4")"
    fi
    ws4_after="$(tail -n "+$((ws4_bind + 1))" "$ws4")"
    if [[ $(grep -cve '^[[:space:]]*$' <<<"$ws4_after") == 1 &&
        $(grep -vE '^[[:space:]]*$' <<<"$ws4_after") == end ]]; then
        pass "only the function's closing end follows the fallback bind"
    else
        fail "fallback bind is not the last statement of the section: ${ws4_after:-nothing}"
    fi
else
    fail "--add failed on an empty bind file: $(cat "$work4/err")"
fi

# The missing-bind-file variant: no binds.lua at all, the section scan skips
# it and the fallback placement rules still apply.
mkdir -p "$work5/.config/hypr"
cp "$HYPR_SOURCE" "$work5/.config/hypr/hyprland.lua"
cp "$WORKSPACES_SOURCE" "$work5/.config/hypr/workspaces.lua"
if out5="$(HOME="$work5" "$SCRIPT" --add "SHIFT + X" "true" 2>"$work5/err")"; then
    ws5="$work5/.config/hypr/workspaces.lua"
    ws5_loop_end="$(grep -n '^    end$' "$ws5" | tail -n1 | cut -d: -f1)"
    ws5_bind="$(grep -n 'hl\.bind(mainMod .. " + SHIFT + X"' "$ws5" | cut -d: -f1)"
    if [[ $out5 == "$ws5:"* && $ws5_loop_end =~ ^[0-9]+$ &&
        $ws5_bind =~ ^[0-9]+$ && $ws5_bind -gt $ws5_loop_end ]]; then
        pass "--add skips a missing bind file and lands outside the loop"
    else
        fail "missing bind file: targeted ${out5:-nothing}, bind at ${ws5_bind:-nowhere}, loop ends at ${ws5_loop_end:-unknown}"
    fi
else
    fail "--add failed with no bind file: $(cat "$work5/err")"
fi

# --rofi-delete: pick a bind, confirm Yes, the bind is gone; dynamic binds
# never reach the picker
mkdir -p "$work/robin"
cat >"$work/robin/rofi" <<'ROFISTUB'
#!/bin/sh
n=$(cat "$ROFI_STATE" 2>/dev/null || echo 0)
n=$((n + 1))
echo "$n" >"$ROFI_STATE"
cat >"$ROFI_STATE.in.$n"
sed -n "${n}p" "$ROFI_RESPONSES"
ROFISTUB
chmod +x "$work/robin/rofi"

cfg_del="$work/del.lua"
printf 'local mainMod = "SUPER"\n' >"$cfg_del"
printf 'hl.bind(mainMod .. " + z", hl.dsp.exec_cmd("no-such-cmd-xyz"))\n' >>"$cfg_del"
printf 'for ws = 1, 5 do\n    hl.bind("SUPER + " .. ws, hl.dsp.focus({workspace = ws}))\nend\n' >>"$cfg_del"

export ROFI_STATE="$work/rofi-count" ROFI_RESPONSES="$work/rofi-responses"
printf '0\nYes\n' >"$ROFI_RESPONSES"
if PATH="$work/robin:$PATH" WAYLAND_DISPLAY=wayland-0 \
        "$SCRIPT" --file "$cfg_del" --rofi-delete >"$work/del-out" 2>"$work/del-err"; then
    if grep -q 'deleted SUPER + z' "$work/del-err" && ! grep -q '" + z"' "$cfg_del"; then
        pass "--rofi-delete removes the confirmed bind"
    else
        fail "--rofi-delete did not remove the bind: $(cat "$work/del-err")"
    fi
    if grep -q 'SUPER + z' "$ROFI_STATE.in.1" && ! grep -q 'dynamic' "$ROFI_STATE.in.1"; then
        pass "--rofi-delete picker lists the static bind and skips dynamic ones"
    else
        fail "--rofi-delete picker rows: $(cat "$ROFI_STATE.in.1" 2>/dev/null)"
    fi
else
    fail "--rofi-delete exited non-zero: $(cat "$work/del-err")"
fi

# --rofi-delete answering No changes nothing
printf 'local mainMod = "SUPER"\n' >"$cfg_del"
printf 'hl.bind(mainMod .. " + z", hl.dsp.exec_cmd("true"))\n' >>"$cfg_del"
rm -f "$ROFI_STATE" "$ROFI_STATE".in.*
printf '0\nNo\n' >"$ROFI_RESPONSES"
if PATH="$work/robin:$PATH" WAYLAND_DISPLAY=wayland-0 \
        "$SCRIPT" --file "$cfg_del" --rofi-delete >/dev/null 2>&1; then
    fail "--rofi-delete accepted the No answer"
else
    if grep -q '" + z"' "$cfg_del"; then
        pass "--rofi-delete keeps the bind when the answer is No"
    else
        fail "--rofi-delete removed the bind despite No"
    fi
fi

# --rofi-delete without a display falls back to nothing and changes nothing
rm -f "$ROFI_STATE" "$ROFI_STATE".in.*
if env -u WAYLAND_DISPLAY -u DISPLAY PATH="$work/robin:$PATH" \
        "$SCRIPT" --file "$cfg_del" --rofi-delete >/dev/null 2>&1; then
    fail "--rofi-delete ran without a display"
else
    if grep -q '" + z"' "$cfg_del"; then
        pass "--rofi-delete is a no-op without a display"
    else
        fail "--rofi-delete edited the config without a display"
    fi
fi

# The cheatsheet renders the keyboard resize/move binds as friendly text:
# resize with pixel deltas, move by direction.
cfg_render="$work/render.lua"
printf 'local mainMod = "SUPER"\n' >"$cfg_render"
printf 'hl.bind(mainMod .. " + SHIFT + left", hl.dsp.window.resize({ x = -50, y = 0, relative = true }), { repeating = true })\n' >>"$cfg_render"
printf 'hl.bind(mainMod .. " + ALT + up", hl.dsp.window.move({ direction = "up" }))\n' >>"$cfg_render"
render_out="$("$SCRIPT" --file "$cfg_render" --plain)"
if grep -q '^SUPER + SHIFT + left.*resize window$' <<<"$render_out"; then
    pass "plain renders resize with arguments"
else
    fail "plain did not render the resize bind: $(grep 'SHIFT + left' <<<"$render_out")"
fi
if grep -q '^SUPER + ALT + up.*move window up$' <<<"$render_out"; then
    pass "plain renders move by direction"
else
    fail "plain did not render the move bind: $(grep 'ALT + up' <<<"$render_out")"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))

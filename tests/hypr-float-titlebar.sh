#!/usr/bin/env bash
# Float-mode titlebar (082): the pure tracking/dispatch logic against a stub
# Hyprland socket pair, and the hypr-float.sh on/off start-stop wiring.
# Everything runs headless — no display, no live session.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TB="$ROOT/modules/hypr-float/home/.local/bin/hypr-float-titlebar.py"
HELPER="$ROOT/modules/hypr-float/home/.local/bin/hypr-float.sh"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
mkdir -p "$work/bin" "$work/state" "$work/home" "$work/sock" "$work/nostub"

# --- python checks: pure logic + stubbed Hyprland sockets --------------------
# The driver imports the app (gi is only touched inside run(), never at
# import), runs its IPC against unix-socket stubs that answer `j/...` from a
# fixture file (rewritten between calls, so answers vary) and logs every
# command, then exercises the controller end to end.
cat >"$work/titlebar-checks.py" <<'PY'
import importlib.util
import json
import socket
import subprocess
import sys
import threading
import time
from pathlib import Path

tb_path, work = sys.argv[1], Path(sys.argv[2])
# Importing the app must not drop __pycache__ next to the repo file.
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location("titlebar", tb_path)
tb = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tb)

PASS = FAIL = 0


def check(name, cond, detail=""):
    global PASS, FAIL
    if cond:
        PASS += 1
        print(f"PASS {name}")
    else:
        FAIL += 1
        print(f"FAIL {name}: {detail}")


# --- pure helpers -------------------------------------------------------------
check(
    "parse_event splits on the first >>",
    tb.parse_event("a>>b>>c") == ("a", "b>>c"),
)
check("parse_event rejects lines without >>", tb.parse_event("nope") is None)
check(
    "parse_event keeps an empty payload (focus loss)",
    tb.parse_event("activewindowv2>>") == ("activewindowv2", ""),
)
lines, rem = tb.event_lines("abc", "de\nf>>")
check(
    "event_lines buffers the partial line",
    lines == ["abcde"] and rem == "f>>",
    repr((lines, rem)),
)
check(
    "normalize_address adds the 0x prefix",
    tb.normalize_address("1a") == "0x1a"
    and tb.normalize_address("0x1a") == "0x1a"
    and tb.normalize_address("") == "",
)

base = {"mapped": True, "hidden": False, "floating": True, "class": "kitty", "fullscreen": 0}
check("should_track accepts a floating window", tb.should_track(base))
check("should_track rejects tiled", not tb.should_track({**base, "floating": False}))
check("should_track rejects true fullscreen", not tb.should_track({**base, "fullscreen": 2}))
check("should_track rejects hidden", not tb.should_track({**base, "hidden": True}))
check("should_track rejects empty class", not tb.should_track({**base, "class": ""}))
check("should_track rejects an empty reply", not tb.should_track({}))
check("should_track rejects a non-dict", not tb.should_track(None))

check(
    "title falls back to class then Window",
    tb.display_title({"title": "t", "class": "c"}) == "t"
    and tb.display_title({"title": "", "class": "c"}) == "c"
    and tb.display_title({}) == "Window",
)

g = tb.bar_geometry({**base, "address": "0x1", "title": "t", "at": [100, 200], "size": [600, 400]})
check(
    "bar sits above the window at the window width",
    g is not None and g["x"] == 100 and g["y"] == 200 - tb.BAR_HEIGHT and g["width"] == 600,
    repr(g),
)
g2 = tb.bar_geometry({**base, "address": "0x1", "title": "t", "at": [0, 10], "size": [60, 400]})
check(
    "bar follows the window past the screen edge and keeps a minimum width",
    g2 is not None and g2["y"] == 10 - tb.BAR_HEIGHT and g2["width"] == tb.MIN_BAR_WIDTH,
    repr(g2),
)
check(
    "bar_geometry hides untracked windows",
    tb.bar_geometry({**base, "fullscreen": 2}) is None,
)

check(
    "parse_colors reads @define-color lines",
    tb.parse_colors("@define-color primary #89b4fa;\n@define-color on_surface #cdd6f4;\n")
    == {"primary": "#89b4fa", "on_surface": "#cdd6f4"},
)
out = tb.render_css({"background": "#111111"})
check("render_css overrides defaults", "alpha(#111111, 0.92)" in out, out)
check(
    "render_css keeps defaults for names colors.css lacks",
    tb.DEFAULT_COLORS["foreground"] in out,
)
check("render_css bakes in the bar height", f"min-width: {tb.BAR_HEIGHT}px" in out)

check(
    "lua_move is a relative move on the address",
    tb.lua_move("0x1a", 5, -3)
    == 'hl.dsp.window.move({ window = "address:0x1a", x = 5, y = -3, relative = true })',
)
check(
    "lua_fullscreen_toggle toggles mode=maximized",
    tb.lua_fullscreen_toggle("0x1a")
    == 'hl.dsp.window.fullscreen({ window = "address:0x1a", mode = "maximized", action = "toggle" })',
)
check(
    "lua_close closes the address",
    tb.lua_close("0x1a") == 'hl.dsp.window.close({ window = "address:0x1a" })',
)
check(
    "minimize evals the guarded 081 global with the window selector",
    tb.lua_minimize("0x1a")
    == 'if HYPR_FLOAT_MINIMIZE then HYPR_FLOAT_MINIMIZE("address:0x1a") end',
)
check(
    "focus changes no longer trigger a refresh (bars track their own window)",
    "activewindowv2" not in tb.EVENTS_OF_INTEREST,
)

# --- GTK import pinning -------------------------------------------------------
# run() imports the GTK stack only when invoked, but the version pinning
# itself needs no display: every namespace must be pinned, or gi resolves
# the newest typelib (Gdk 4.0 on a dual-toolkit host) and the GTK3
# GtkLayerShell import dies with "'4.0' is already loaded" — observed
# live during 082's verification. Run the app's real import in a fresh
# subprocess, the way the app meets it.
if importlib.util.find_spec("gi") is not None:
    probe = (
        "import importlib.util, sys\n"
        "sys.dont_write_bytecode = True\n"
        f"spec = importlib.util.spec_from_file_location('tb', {tb_path!r})\n"
        "tb = importlib.util.module_from_spec(spec)\n"
        "spec.loader.exec_module(tb)\n"
        "GLib, Gdk, Gtk, GLS, Pango = tb.import_gtk()\n"
        "assert Gtk.get_major_version() == 3, Gtk.get_major_version()\n"
        "print('ok')\n"
    )
    proc = subprocess.run(
        [sys.executable, "-c", probe], capture_output=True, text=True, timeout=120
    )
    check(
        "import_gtk pins the GTK3 stack (no unpinned Gdk)",
        proc.returncode == 0 and "ok" in proc.stdout,
        proc.stderr[-400:],
    )
else:
    print("PASS gi is not installed; GTK import pinning skipped")

# --- stubbed Hyprland sockets ---------------------------------------------------
sockdir = work / "sock"
cmdlog = work / "cmds"
fixture = work / "fixture.json"

WIN1 = {
    "address": "0x1a",
    "mapped": True,
    "hidden": False,
    "floating": True,
    "class": "kitty",
    "title": "zsh",
    "at": [100, 200],
    "size": [600, 400],
    "fullscreen": 0,
}
WIN2 = {**WIN1, "address": "0x2b", "title": "nvim", "at": [900, 300], "size": [800, 500]}
EVENT_SCRIPT = [
    "openwindow>>1a,1,kitty,zsh",
    "closewindow>>1a",
    "bogus-line",
    "windowtitlev2>>1a,zsh 2",
    "changefloatingmode>>1a,1",
]


def serve_requests():
    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    srv.bind(str(sockdir / ".socket.sock"))
    srv.listen(4)
    while True:
        conn, _ = srv.accept()
        with conn:
            data = conn.recv(65536).decode()
            with open(cmdlog, "a") as f:
                f.write(data + "\n")
            conn.sendall((fixture.read_text() if data.startswith("j/") else "ok").encode())


def serve_events():
    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    srv.bind(str(sockdir / ".socket2.sock"))
    srv.listen(1)
    conn, _ = srv.accept()
    for line in EVENT_SCRIPT:
        conn.sendall((line + "\n").encode())
        time.sleep(0.01)
    time.sleep(5)
    conn.close()


threading.Thread(target=serve_requests, daemon=True).start()
threading.Thread(target=serve_events, daemon=True).start()

ipc = tb.HyprlandIpc(sockdir)
fixture.write_text(json.dumps([WIN1, WIN2]))
check("clients parses the reply", ipc.clients() == [WIN1, WIN2])

states = []
ctl = tb.TitlebarController(ipc, states.append)
ctl.refresh()
check(
    "refresh tracks every floating window with its own bar",
    sorted(ctl.bars) == ["0x1a", "0x2b"]
    and ctl.bars["0x1a"]["title"] == "zsh"
    and ctl.bars["0x1a"]["x"] == 100
    and ctl.bars["0x1a"]["y"] == 200 - tb.BAR_HEIGHT
    and ctl.bars["0x2b"]["title"] == "nvim"
    and ctl.bars["0x2b"]["width"] == 800
    and not ctl.bars["0x1a"]["maximized"],
    repr(ctl.bars),
)
check("refresh pushes the states to the view", bool(states) and states[-1] is ctl.bars)

fixture.write_text(json.dumps([WIN1, {**WIN2, "floating": False}]))
ctl.refresh()
check(
    "a tiled window loses only its bar",
    sorted(ctl.bars) == ["0x1a"],
    repr(sorted(ctl.bars)),
)

fixture.write_text(json.dumps([{**WIN1, "fullscreen": 2}, WIN2]))
ctl.refresh()
check(
    "true fullscreen loses only that window's bar",
    sorted(ctl.bars) == ["0x2b"],
    repr(sorted(ctl.bars)),
)

fixture.write_text(json.dumps([WIN1, {**WIN2, "fullscreen": 1}]))
ctl.refresh()
check(
    "maximized stays tracked with the restore flag",
    ctl.bars["0x2b"]["maximized"],
)

fixture.write_text(json.dumps([]))
ctl.refresh()
check("no windows leaves no bars", ctl.bars == {})

# --- actions reach the socket with the exact commands --------------------------
fixture.write_text(json.dumps([WIN1, WIN2]))
ctl.refresh()
ctl.drag("0x1a", 10, -5)
ctl.toggle_maximize("0x2b")
ctl.close("0x2b")
ctl.minimize("0x1a")
cmds = cmdlog.read_text().splitlines()
check(
    "drag dispatches a relative move on the bar's own address",
    "/dispatch " + tb.lua_move("0x1a", 10, -5) in cmds,
    repr(cmds),
)
check(
    "maximize toggles fullscreen mode=maximized on the bar's window",
    "/dispatch " + tb.lua_fullscreen_toggle("0x2b") in cmds,
)
check(
    "close dispatches window.close on the bar's window",
    "/dispatch " + tb.lua_close("0x2b") in cmds,
)
check(
    "minimize evals the 081 global with the bar's window",
    "/eval " + tb.lua_minimize("0x1a") in cmds,
)
check(
    "drag state follows the dispatch",
    ctl.bars["0x1a"]["x"] == 110
    and ctl.bars["0x1a"]["y"] == 200 - tb.BAR_HEIGHT - 5,
    repr(ctl.bars["0x1a"]),
)
# Mid-drag a poll reply must not overwrite the dragged bar: the dispatches
# own its position until the release re-syncs; the other bars keep
# refreshing from the compositor.
fixture.write_text(json.dumps([{**WIN1, "at": [999, 999]}, {**WIN2, "at": [10, 20]}]))
ctl.dragging = "0x1a"
ctl.refresh()
check(
    "poll refresh skipped mid-drag for the dragged bar only",
    ctl.bars["0x1a"]["x"] == 110
    and ctl.bars["0x1a"]["y"] == 200 - tb.BAR_HEIGHT - 5
    and ctl.bars["0x2b"]["x"] == 10,
    repr(ctl.bars),
)
ctl.dragging = None
ctl.refresh()
check(
    "refresh resumes after the drag ends",
    ctl.bars["0x1a"]["x"] == 999 and ctl.bars["0x1a"]["y"] == 999 - tb.BAR_HEIGHT,
)

# --- event stream ----------------------------------------------------------------
ev = ipc.open_events()
buf = ""
got = []
ev.settimeout(3)
try:
    while len(got) < len(EVENT_SCRIPT):
        chunk = ev.recv(4096)
        if not chunk:
            break
        more, buf = tb.event_lines(buf, chunk.decode())
        got.extend(more)
except socket.timeout:
    pass
ev.close()
check("event stream delivers every line", got == EVENT_SCRIPT, repr(got))
parsed = [tb.parse_event(line) for line in got]
check(
    "parse_event handles the real payload shapes",
    parsed[0] == ("openwindow", "1a,1,kitty,zsh")
    and parsed[2] is None
    and parsed[3] == ("windowtitlev2", "1a,zsh 2"),
    repr(parsed),
)
check(
    "the tracked events are all in the interest set",
    all(
        tb.parse_event(e)[0] in tb.EVENTS_OF_INTEREST
        for e in (EVENT_SCRIPT[0], EVENT_SCRIPT[1], EVENT_SCRIPT[4])
    ),
)

print(f"{PASS} passed, {FAIL} failed")
sys.exit(1 if FAIL else 0)
PY

if command -v python3 >/dev/null 2>&1; then
    py_out="$(python3 "$work/titlebar-checks.py" "$TB" "$work" 2>&1)"
    py_rc=$?
    P=$(grep -c '^PASS' <<<"$py_out" || true)
    F=$(grep -c '^FAIL' <<<"$py_out" || true)
    PASS=$((PASS + P))
    FAIL=$((FAIL + F))
    if ((py_rc != 0)) && ((F == 0)); then
        fail "python driver crashed: $py_out"
    fi
    printf '%s\n' "$py_out"
else
    pass "python3 is not installed; titlebar logic checks skipped"
fi

# --- hypr-float.sh on/off start-stop wiring --------------------------------------
cat >"$work/bin/hyprctl" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >>"$HYPRCTL_LOG"
case "$1" in
    getoption)
        case "$2" in
            general:gaps_in) printf 'int: 5\nset: true\n' ;;
            general:gaps_out) printf 'int: 7\nset: true\n' ;;
            general:border_size) printf 'int: 2\nset: true\n' ;;
            *) printf 'no such option\n' ;;
        esac
        ;;
    repl) printf '0x1\n' ;;
esac
exit 0
EOF
chmod +x "$work/bin/hyprctl"

# Stub titlebar: log the start, then idle so kill -0 / kill see a real pid.
cat >"$work/bin/hypr-float-titlebar.py" <<'EOF'
#!/bin/sh
printf 'started %s\n' "$$" >>"$TB_LOG"
exec sleep 60
EOF
chmod +x "$work/bin/hypr-float-titlebar.py"

export PATH="$work/bin:$PATH"
export STATE_DIR="$work/state"
export HYPRCTL_LOG="$work/calls"
export TB_LOG="$work/tb"
export HYPRLAND_INSTANCE_SIGNATURE="test-instance"
export HOME="$work/home"
: >"$HYPRCTL_LOG"
: >"$TB_LOG"

PIDFILE="$STATE_DIR/hypr-float-titlebar.pid"
cleanup() {
    if [[ -r $PIDFILE ]]; then
        kill "$(cat "$PIDFILE")" 2>/dev/null || true
    fi
    rm -rf "$work"
}
trap cleanup EXIT

out="$("$HELPER" on)"
if [[ $out == *'titlebar started'* ]] && [[ -r $PIDFILE ]]; then
    pass "on starts the titlebar and records its pid"
else
    fail "on did not start the titlebar: $out"
fi
# The stub runs in the background; wait for it to log its start.
for _ in $(seq 1 20); do
    [[ -s $TB_LOG ]] && break
    sleep 0.1
done
started="$(grep -c '^started ' "$TB_LOG" || true)"
if [[ $started == 1 ]]; then
    pass "the titlebar binary actually ran"
else
    fail "the titlebar binary ran $started times"
fi
tbpid="$(cat "$PIDFILE" 2>/dev/null)"
if [[ $tbpid =~ ^[0-9]+$ ]] && kill -0 "$tbpid" 2>/dev/null; then
    pass "the recorded pid is alive"
else
    fail "the recorded pid is not alive: $tbpid"
fi

# Re-enabling (the resync path after a config reload) must not stack bars.
"$HELPER" on >/dev/null 2>&1
started="$(grep -c '^started ' "$TB_LOG" || true)"
if [[ $started == 1 ]]; then
    pass "re-enabling does not stack a second titlebar"
else
    fail "re-enabling stacked bars: $started started lines"
fi

: >"$TB_LOG"
out="$("$HELPER" on --dry-run)"
if [[ $out == *'would start the titlebar'* ]] && [[ ! -s $TB_LOG ]]; then
    pass "dry-run on only plans the titlebar"
else
    fail "dry-run on leaked a titlebar start"
fi

out="$("$HELPER" off)"
dead=0
for _ in $(seq 1 20); do
    kill -0 "$tbpid" 2>/dev/null || { dead=1; break; }
    sleep 0.1
done
if ((dead)) && [[ ! -e $PIDFILE ]]; then
    pass "off stops the titlebar and removes the pidfile"
else
    fail "off left the titlebar running (dead=$dead)"
fi

# A missing titlebar binary is a warning, not a failure: float mode still
# turns on. Explicit PATH with only what the helper itself needs (the
# shebang interpreter, the hyprctl stub, the coreutils it calls) and no
# titlebar — the host's ~/.local/bin could provide the real script and
# mask the guard.
for tool in bash grep sed mktemp mkdir chmod mv; do
    ln -sf "$(command -v "$tool")" "$work/nostub/$tool"
done
cp "$work/bin/hyprctl" "$work/nostub/hyprctl"
rm -f "$PIDFILE"
if out="$(env -i PATH="$work/nostub" HOME="$HOME" STATE_DIR="$STATE_DIR" \
    HYPRCTL_LOG="$HYPRCTL_LOG" HYPRLAND_INSTANCE_SIGNATURE="$HYPRLAND_INSTANCE_SIGNATURE" \
    "$HELPER" on 2>"$work/err-nostub")"; then
    if grep -q 'continuing without the titlebar' "$work/err-nostub" && [[ ! -e $PIDFILE ]]; then
        pass "on without the titlebar binary warns and continues"
    else
        fail "on without the titlebar binary: $(cat "$work/err-nostub")"
    fi
else
    fail "on failed without the titlebar binary"
fi
"$HELPER" off >/dev/null 2>&1

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))

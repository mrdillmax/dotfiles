#!/usr/bin/env python3
"""hypr-float-titlebar — a floating titlebar for the focused floating window.

Part of the hypr-float module (Windows-like float mode). A gtk-layer-shell
panel that tracks the focused floating window over Hyprland IPC: it shows the
window title plus minimize/maximize/close buttons and is draggable to move
the window. hypr-float.sh starts it with `on` and stops it with `off`.

Tracking works on two legs, because Hyprland has no position/size IPC event
(verified against the v0.57.2 source: `movewindow` fires only on workspace
changes):

- the event socket (.socket2.sock) pushes focus/open/close/title/workspace
  changes; any event of interest triggers a refresh;
- a 100 ms timer polls `activewindow -j` so external moves and resizes are
  picked up while the bar is up.

Both sockets are spoken directly (the same protocol hyprctl uses: write
`{flags}/{command}` to .socket.sock, read the reply until the server closes;
0.57 parses `dispatch` as Lua, so every action is a Lua dispatcher wrapped
in hl.dispatch() server-side). Dispatches address the tracked window by
`address:0x...`, never the "active window", so a click cannot act on a
window the focus moved to in the meantime.

Drag: the bar moves with the window, so pointer deltas measured inside the
bar are relative to a frame that keeps moving. Each motion event therefore
dispatches the delta from the press point to the current pointer position
(relative=true). With the bar anchored to the window, that is an exact
fixed point — window_new = window_old + (r_now - r_press) — independent of
the path the pointer took, so a dropped event only delays, never derails.

Colors: the matugen template renders ~/.config/hypr-float/colors.css (the
generic @define-color dump, same as waybar's). When present, its values
override the dark fallback palette below; SIGUSR2 reloads them.

Usage: hypr-float-titlebar.py   (started by hypr-float.sh, not by hand)
"""

import json
import os
import re
import signal
import socket
import sys
from pathlib import Path

BAR_HEIGHT = 36
MIN_BAR_WIDTH = 220
POLL_INTERVAL_MS = 100

# socket2 events that can change what the bar shows. Anything else (layer
# surfaces, submaps, workspace switches without a focus change, ...) is
# ignored — a refresh costs a socket round trip.
EVENTS_OF_INTEREST = frozenset(
    {
        "activewindowv2",
        "openwindow",
        "closewindow",
        "kill",
        "windowtitlev2",
        "movewindow",
        "movewindowv2",
        "changefloatingmode",
        "fullscreen",
        "pin",
        "minimized",
    }
)

# The 081 minimize lives in hypr-float.lua as a global (tag + move to
# special:minimized + follow=false); eval calls it instead of duplicating
# the logic here. Same guard style as hypr-float.sh's rule toggles.
MINIMIZE_EVAL = "if HYPR_FLOAT_MINIMIZE then HYPR_FLOAT_MINIMIZE() end"

# Dark fallbacks; the matugen colors.css overrides these names.
DEFAULT_COLORS = {
    "background": "#1e1e2e",  # surface_container
    "foreground": "#cdd6f4",  # on_surface
    "danger": "#f38ba8",  # error
    "on-danger": "#11111b",  # on_error
}

CSS_TEMPLATE = """\
window {
  background-color: transparent;
}

#bar {
  background-color: alpha(%(background)s, 0.92);
  border-radius: 10px;
}

#title {
  color: %(foreground)s;
  font-family: "Inter", "JetBrainsMono Nerd Font Propo", "JetBrainsMono Nerd Font", Roboto, Helvetica, Arial, sans-serif;
  font-size: 13px;
  font-weight: 600;
  padding: 0 12px;
}

button {
  background-color: transparent;
  background-image: none;
  border: none;
  box-shadow: none;
  outline: none;
  color: %(foreground)s;
  /* Icon glyphs come from the Nerd Font; Inter carries none of them and
   * Pango falls through to the next family (same trick as waybar). */
  font-family: "JetBrainsMono Nerd Font Propo", "JetBrainsMono Nerd Font", sans-serif;
  font-size: 14px;
  min-width: %(bar_height)dpx;
  min-height: %(bar_height)dpx;
  padding: 0;
  margin: 0;
  border-radius: 8px;
}

button:hover {
  background-color: rgba(255, 255, 255, 0.1);
}

button.tb-close:hover {
  background-color: %(danger)s;
  color: %(on-danger)s;
}
"""

# Font Awesome 5 window-control glyphs (verified against the FA5 cheatsheet);
# the Nerd Font patches them in, and control-center already ships f00d/f2d0.
ICON_MINIMIZE = "\uf2d1"
ICON_MAXIMIZE = "\uf2d0"
ICON_RESTORE = "\uf2d2"
ICON_CLOSE = "\uf00d"


# --------------------------------------------------------------------------
# Pure helpers (no GTK, no sockets — unit-tested)
# --------------------------------------------------------------------------


def parse_event(line):
    """One socket2 line -> (event, payload), or None when malformed.

    The wire format is `EVENT>>DATA`; DATA may be empty (focus loss) and
    events are newline-terminated by the server.
    """
    event, sep, payload = line.partition(">>")
    if not sep or not event:
        return None
    return event, payload


def event_lines(buffer, chunk):
    """Feed a chunk of socket text; return (complete_lines, remainder)."""
    buffer += chunk
    lines = buffer.split("\n")
    return lines[:-1], lines[-1]


def normalize_address(addr):
    """Event addresses arrive without the 0x prefix; the JSON has it."""
    if not addr:
        return ""
    return addr if addr.startswith("0x") else "0x" + addr


def should_track(win):
    """Bar material = a mapped, non-hidden, floating window with a class,
    not in true fullscreen (internal state 2). Empty classes are Xwayland
    drag proxies; maximized (state 1) windows stay trackable."""
    if not isinstance(win, dict) or not win:
        return False
    if not win.get("mapped") or win.get("hidden"):
        return False
    if not win.get("floating"):
        return False
    if not win.get("class"):
        return False
    return win.get("fullscreen") != 2


def display_title(win):
    return win.get("title") or win.get("class") or "Window"


def bar_geometry(win):
    """Window JSON -> bar state dict, or None when the bar must hide.

    x/width are the window's logical geometry; y is the bar's own top:
    above the window, clamped to overlap its top edge near the screen top.
    """
    if not should_track(win):
        return None
    at = win.get("at") or [0, 0]
    size = win.get("size") or [0, 0]
    return {
        "address": win.get("address", ""),
        "title": display_title(win),
        "x": int(at[0]),
        "y": max(0, int(at[1]) - BAR_HEIGHT),
        "width": max(MIN_BAR_WIDTH, int(size[0])),
        "maximized": win.get("fullscreen") == 1,
    }


def parse_colors(text):
    """A matugen colors.css -> {name: value} for @define-color lines."""
    colors = {}
    for match in re.finditer(r"@define-color\s+(\S+)\s+([^;]+);", text):
        colors[match.group(1)] = match.group(2).strip()
    return colors


def render_css(palette):
    """Fill CSS_TEMPLATE with palette values, falling back to defaults."""
    colors = dict(DEFAULT_COLORS)
    colors.update(palette)
    return CSS_TEMPLATE % {**colors, "bar_height": BAR_HEIGHT}


def lua_move(addr, dx, dy):
    return (
        'hl.dsp.window.move({ window = "address:%s", x = %d, y = %d,'
        " relative = true })" % (addr, dx, dy)
    )


def lua_fullscreen_toggle(addr):
    return (
        'hl.dsp.window.fullscreen({ window = "address:%s",'
        ' mode = "maximized", action = "toggle" })' % addr
    )


def lua_close(addr):
    return 'hl.dsp.window.close({ window = "address:%s" })' % addr


def colors_path():
    config = os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")
    return Path(config) / "hypr-float" / "colors.css"


def load_palette():
    """matugen colors when present, empty palette otherwise (defaults)."""
    try:
        return parse_colors(colors_path().read_text())
    except OSError:
        return {}


# --------------------------------------------------------------------------
# Hyprland IPC (plain sockets, no GTK)
# --------------------------------------------------------------------------


class HyprlandIpc:
    """Talks to the two Hyprland unix sockets the way hyprctl does."""

    def __init__(self, sock_dir):
        self.sock_dir = Path(sock_dir)

    def _request(self, command):
        path = self.sock_dir / ".socket.sock"
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
            sock.settimeout(5.0)  # the same budget hyprctl uses
            sock.connect(str(path))
            sock.sendall(command.encode())
            chunks = []
            while True:
                data = sock.recv(8192)
                if not data:
                    break
                chunks.append(data)
        return b"".join(chunks).decode(errors="replace")

    def active_window(self):
        """`activewindow -j` -> window dict; {} when none or unparsable."""
        try:
            reply = self._request("j/activewindow")
        except OSError as exc:
            print(f"hypr-float-titlebar: query failed: {exc}", file=sys.stderr)
            return {}
        try:
            win = json.loads(reply)
        except json.JSONDecodeError:
            return {}
        return win if isinstance(win, dict) else {}

    def _request_logged(self, command, label):
        reply = self._request(command)
        # A Lua failure replies "error: ..." (Hyprland's eval path returns
        # the Lua error string; pyprland classifies replies the same way);
        # success is "ok".
        if reply.startswith("error:"):
            print(f"hypr-float-titlebar: {label} failed: {reply}", file=sys.stderr)
        return reply

    def dispatch(self, lua):
        self._request_logged("/dispatch " + lua, "dispatch")

    def eval_lua(self, lua):
        self._request_logged("/eval " + lua, "eval")

    def open_events(self):
        sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        sock.connect(str(self.sock_dir / ".socket2.sock"))
        return sock


# --------------------------------------------------------------------------
# Controller: window state -> bar state, actions -> IPC commands
# --------------------------------------------------------------------------


class TitlebarController:
    def __init__(self, ipc, on_state):
        self.ipc = ipc
        self.on_state = on_state
        self.state = None
        # Set by the view while a drag is in flight; refresh() then skips
        # so a poll reply from before the move landed cannot snap the bar
        # back (the dispatches own the position until the release).
        self.dragging = False

    def refresh(self):
        if self.dragging:
            return True  # keep the poll timer running
        state = bar_geometry(self.ipc.active_window())
        self.state = state
        self.on_state(state)
        return True  # keep the poll timer running

    def _address(self):
        return self.state["address"] if self.state else ""

    def minimize(self):
        self.ipc.eval_lua(MINIMIZE_EVAL)

    def toggle_maximize(self):
        addr = self._address()
        if addr:
            self.ipc.dispatch(lua_fullscreen_toggle(addr))

    def close(self):
        addr = self._address()
        if addr:
            self.ipc.dispatch(lua_close(addr))

    def drag(self, dx, dy):
        """Move the tracked window by a pointer delta, then follow it.

        The delta is always press-point-to-now (see the module docstring),
        so the view can reposition the bar by the same amount immediately;
        a later refresh re-syncs from the compositor either way.
        """
        addr = self._address()
        if not addr or (dx == 0 and dy == 0):
            return
        self.ipc.dispatch(lua_move(addr, dx, dy))
        self.state["x"] += dx
        self.state["y"] += dy
        self.on_state(self.state)


# --------------------------------------------------------------------------
# GTK view
# --------------------------------------------------------------------------


def import_gtk():
    """Import the pinned GTK3 stack and return the gi modules.

    Every namespace must be pinned before any import: gi resolves an
    unpinned namespace to the newest typelib, so an unpinned Gdk loads
    4.0 on a host with both toolkits, and the GTK3 GtkLayerShell import
    then dies with "'4.0' is already loaded" (seen during live
    verification of 082).
    """
    import gi

    gi.require_version("Gtk", "3.0")
    gi.require_version("Gdk", "3.0")
    gi.require_version("GtkLayerShell", "0.1")
    gi.require_version("Pango", "1.0")
    from gi.repository import GLib, Gdk, Gtk, GtkLayerShell, Pango

    return GLib, Gdk, Gtk, GtkLayerShell, Pango


def run():
    GLib, Gdk, Gtk, GtkLayerShell, Pango = import_gtk()

    his = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
    if not his:
        sys.exit(
            "hypr-float-titlebar: not inside a Hyprland session"
            " (HYPRLAND_INSTANCE_SIGNATURE is unset)"
        )
    runtime = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    ipc = HyprlandIpc(Path(runtime) / "hypr" / his)
    if not (ipc.sock_dir / ".socket2.sock").exists():
        sys.exit(f"hypr-float-titlebar: no Hyprland sockets in {ipc.sock_dir}")

    display = Gdk.Display.get_default()
    if display is None:
        sys.exit("hypr-float-titlebar: no Wayland display")
    screen = display.get_default_screen()

    window = Gtk.Window()
    window.set_title("hypr-float-titlebar")
    window.set_decorated(False)
    # RGBA visual so the rounded panel corners are transparent.
    rgba = screen.get_rgba_visual()
    if rgba is not None:
        window.set_visual(rgba)

    GtkLayerShell.init_for_window(window)
    GtkLayerShell.set_layer(window, GtkLayerShell.Layer.TOP)
    GtkLayerShell.set_namespace(window, "hypr-float-titlebar")
    GtkLayerShell.set_exclusive_zone(window, 0)
    GtkLayerShell.set_keyboard_interactivity(
        window, GtkLayerShell.KeyboardMode.NONE
    )
    # Anchor the top-left corner so the margins in apply_state place the
    # surface at absolute coordinates: the protocol centers a surface with
    # no anchor and ignores margins on edges that are not anchored
    # (wlr-layer-shell set_anchor/set_margin), which parked the bar
    # mid-screen regardless of the window.
    GtkLayerShell.set_anchor(window, GtkLayerShell.Edge.TOP, True)
    GtkLayerShell.set_anchor(window, GtkLayerShell.Edge.LEFT, True)

    bar = Gtk.EventBox()
    bar.set_name("bar")
    bar.add_events(
        Gdk.EventMask.BUTTON_PRESS_MASK
        | Gdk.EventMask.BUTTON_RELEASE_MASK
        | Gdk.EventMask.POINTER_MOTION_MASK
    )
    window.add(bar)

    box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
    bar.add(box)

    title = Gtk.Label()
    title.set_name("title")
    title.set_ellipsize(Pango.EllipsizeMode.END)
    title.set_xalign(0.5)
    box.pack_start(title, True, True, 0)

    def make_button(icon, css_class, on_click):
        button = Gtk.Button(label=icon)
        button.set_relief(Gtk.ReliefStyle.NONE)
        button.set_can_focus(False)
        button.get_style_context().add_class(css_class)
        button.connect("clicked", lambda _b: on_click())
        box.pack_start(button, False, False, 0)
        return button

    make_button(ICON_MINIMIZE, "tb-min", lambda: controller.minimize())
    maximize_button = make_button(
        ICON_MAXIMIZE, "tb-max", lambda: controller.toggle_maximize()
    )
    make_button(ICON_CLOSE, "tb-close", lambda: controller.close())

    provider = Gtk.CssProvider()

    def apply_css():
        provider.load_from_data(render_css(load_palette()).encode())

    apply_css()
    Gtk.StyleContext.add_provider_for_screen(
        screen, provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
    )

    # --- state -> widgets ---------------------------------------------------
    last_monitor = [None]
    last_geometry = [None]

    def apply_state(state):
        if state is None:
            window.hide()
            last_geometry[0] = None
            return
        title.set_text(state["title"])
        maximize_button.set_label(ICON_RESTORE if state["maximized"] else ICON_MAXIMIZE)
        geometry = (state["x"], state["y"], state["width"])
        if geometry == last_geometry[0]:
            return
        last_geometry[0] = geometry
        # The window's center picks the monitor; margins are relative to
        # that monitor's logical origin (Hyprland window coords are global).
        monitor = display.get_monitor_at_point(
            state["x"] + state["width"] // 2, state["y"] + BAR_HEIGHT // 2
        )
        if monitor is None and display.get_n_monitors() > 0:
            monitor = display.get_monitor(0)
        if monitor is not None and monitor is not last_monitor[0]:
            GtkLayerShell.set_monitor(window, monitor)
            last_monitor[0] = monitor
        origin = monitor.get_geometry() if monitor is not None else None
        window.set_size_request(state["width"], BAR_HEIGHT)
        GtkLayerShell.set_margin(
            window, GtkLayerShell.Edge.LEFT, max(0, state["x"] - (origin.x if origin else 0))
        )
        GtkLayerShell.set_margin(
            window, GtkLayerShell.Edge.TOP, max(0, state["y"] - (origin.y if origin else 0))
        )
        window.show_all()

    # --- drag ----------------------------------------------------------------
    # A Wayland surface gets no implicit pointer grab, so the pointer can
    # leave the bar mid-drag; motion without button 1 then ends the drag.
    # Re-entering resumes with the press point still as the reference.
    # controller.dragging suppresses poll refreshes mid-drag; the release
    # re-syncs from the compositor.
    drag_origin = [0, 0]

    def on_press(_widget, event):
        if event.button != 1:
            return False
        controller.dragging = True
        drag_origin[0] = event.x
        drag_origin[1] = event.y
        return True

    def on_release(_widget, event):
        if controller.dragging and event.button == 1:
            controller.dragging = False
            controller.refresh()  # re-sync after the last dispatch
        return False

    def on_motion(_widget, event):
        if not controller.dragging:
            return False
        if not event.state & Gdk.ModifierType.BUTTON1_MASK:
            controller.dragging = False  # released outside the bar
            return False
        controller.drag(
            event.x - drag_origin[0], event.y - drag_origin[1]
        )
        return True

    bar.connect("button-press-event", on_press)
    bar.connect("button-release-event", on_release)
    bar.connect("motion-notify-event", on_motion)

    # --- wiring ----------------------------------------------------------------
    controller = TitlebarController(ipc, apply_state)

    events_sock = ipc.open_events()
    event_buffer = ""

    def on_event_data(_source, _condition):
        nonlocal event_buffer
        try:
            chunk = events_sock.recv(65536)
        except OSError:
            chunk = b""
        if not chunk:
            # Hyprland went away (or the socket broke): the bar has nothing
            # to track; leave instead of spinning on failed queries.
            GLib.idle_add(Gtk.main_quit)
            return False
        lines, event_buffer = event_lines(event_buffer, chunk.decode(errors="replace"))
        for line in lines:
            parsed = parse_event(line)
            if parsed and parsed[0] in EVENTS_OF_INTEREST:
                controller.refresh()
        return True

    GLib.io_add_watch(events_sock.fileno(), GLib.IO_IN, on_event_data)
    GLib.timeout_add(POLL_INTERVAL_MS, controller.refresh)

    def on_quit(_signum, _frame):
        Gtk.main_quit()

    signal.signal(signal.SIGTERM, on_quit)
    signal.signal(signal.SIGINT, on_quit)

    def on_reload_colors(_signum, _frame):
        apply_css()

    signal.signal(signal.SIGUSR2, on_reload_colors)

    controller.refresh()
    Gtk.main()


if __name__ == "__main__":
    run()

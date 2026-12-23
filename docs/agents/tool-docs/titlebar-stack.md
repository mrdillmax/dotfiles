# Titlebar stack: python-gobject, gtk3, gtk-layer-shell reference

Cluster file covering the GTK3/PyGObject stack used by
`hypr-float-titlebar.py` (hypr-float module, task 082): one floating
titlebar per floating window. Installed versions 2026-12-18
(`pacman -Q`): **python-gobject 3.58.2-1**, **gtk3 1:3.24.52-2**,
**gtk-layer-shell 0.10.1-1**, **python 3.14.10-1**.

Sources, by trust order when they disagree:

- **repo script**: `modules/hypr-float/.local/bin/hypr-float-titlebar.py`
  read whole 2026-12-18 — the primary source for how the stack is used.
  Its docstring records placement facts **verified against the Hyprland
  v0.57.2 source** (src/render/Renderer.cpp arrangeLayerArray) during the
  082 live check; treated as the script's claim, cited as such.
- **installed header**: `/usr/include/gtk-layer-shell/gtk-layer-shell.h`
  (gtk-layer-shell 0.10.1-1), read 2026-12-18; package file list via
  `pacman -Ql gtk-layer-shell`.
- **repo lifecycle**: `modules/hypr-float/.local/bin/hypr-float.sh`,
  `modules/hypr-float/module.conf`,
  `modules/matugen/.config/matugen/config.toml.in:94` (post_hook).

Stamp format: `[version | date | source]`, see `INDEX.md`. Library facts
are stamped with the package that provides them.

## python-gobject — gi introspection bindings

- `import gi`, then **pin every namespace with `gi.require_version`
  before any `gi.repository` import**: gi resolves an unpinned namespace
  to the newest typelib, so on a host with both GTK3 and GTK4 an unpinned
  `Gdk` loads 4.0 and the GTK3 `GtkLayerShell` import then dies with
  `'4.0' is already loaded` (observed during the 082 live verification —
  `import_gtk` docstring). The script pins Gtk 3.0, Gdk 3.0, GtkLayerShell
  0.1, Pango 1.0, then imports GLib, Gdk, Gtk, GtkLayerShell, Pango.
  `[repo hypr-float-titlebar.py:402-419 | python-gobject 3.58.2-1 |
  2026-12-18]`
- Main-loop helpers: `GLib.io_add_watch(fd, GLib.IO_IN, cb)` on the
  Hyprland event socket fd, `GLib.timeout_add(100, cb)` poll timer,
  `GLib.idle_add(Gtk.main_quit)` to quit from inside a callback (used
  when the event socket closes — Hyprland went away). Callback returns
  control the watch (True keeps, False removes).
  `[repo script:615-634]`
- POSIX signals via `signal.signal`: SIGTERM/SIGINT → `Gtk.main_quit`,
  SIGUSR2 → reload the CSS provider. `[repo script:636-645]`

## gtk3 — widgets, CSS, pointer events

- Per-bar window: `Gtk.Window()` + `set_decorated(False)`; **RGBA visual
  for transparent rounded corners**: `screen.get_rgba_visual()` →
  `window.set_visual(rgba)` (guarded for None). `[repo script:454-460]`
- CSS: `Gtk.CssProvider().load_from_data(...)` +
  `Gtk.StyleContext.add_provider_for_screen(screen, provider,
  STYLE_PROVIDER_PRIORITY_APPLICATION)`. Node ids via `widget.set_name`
  (CSS `#bar`, `#title`), extra classes via
  `get_style_context().add_class` (`button.tb-close:hover`). The CSS uses
  `alpha(color, 0.92)`, `border-radius`, and a font-family fall-through
  list — Nerd Font glyphs are carried by the first families, Pango falls
  through the rest (same trick as waybar). `[repo script:98-142,441-449]`
- Raw pointer events need an `Gtk.EventBox`: `add_events(Gdk.EventMask.
  BUTTON_PRESS_MASK | BUTTON_RELEASE_MASK | POINTER_MOTION_MASK)` and
  connect `button-press-event` / `button-release-event` /
  `motion-notify-event`; `event.x`/`event.y` are bar-relative;
  `event.state & Gdk.ModifierType.BUTTON1_MASK` detects the held button.
  **Wayland surfaces get no implicit pointer grab** — the pointer can
  leave the bar mid-drag; motion without button 1 ends the drag, and
  re-entering resumes with the press point still as reference.
  `[repo script:483-489,554-589]`
- Label ellipsize: `set_ellipsize(Pango.EllipsizeMode.END)`, `set_xalign`;
  buttons: `set_relief(Gtk.ReliefStyle.NONE)`, `set_can_focus(False)`.
  `[repo script:495-508]`
- Monitor geometry: `Gdk.Display.get_default()`,
  `display.get_monitor_at_point(x, y)` (the window's center picks the
  monitor; a layer surface cannot span monitors), `display.get_monitor(0)`
  fallback, `monitor.get_geometry()` for the logical origin. Hyprland
  window coordinates are global. `[repo script:436-439,528-541]`
- Event loop: `Gtk.main()` / `Gtk.main_quit()`. `[repo script:624,648]`

## gtk-layer-shell — layer-shell surfaces

- Package 0.10.1-1 ships the C library (`libgtk-layer-shell.so.0`), the
  GI typelib (`/usr/lib/girepository-1.0/GtkLayerShell-0.1.typelib`) and
  the header; the GI namespace is `GtkLayerShell` 0.1. `[pacman -Ql |
  0.10.1-1 | 2026-12-18]`
- Per-window setup: `GtkLayerShell.init_for_window(window)`,
  `set_layer(Layer.TOP)`, `set_namespace("hypr-float-titlebar")`,
  `set_keyboard_interactivity(KeyboardMode.NONE)`.
  `[repo script:462-474]`
- **Corner anchor + explicit size = absolute placement**: anchoring two
  perpendicular edges anchors the surface to that corner (header); two
  opposite edges stretch across the screen. With TOP+LEFT anchored and an
  explicit size request, the surface lands at monitor bounds + margins —
  margins are added as-is, no clamping, negative values allowed (Hyprland
  v0.57.2 arrangeLayerArray, per the script docstring). A surface with no
  anchor is centered by the protocol and margins on unanchored edges are
  ignored — that parked the bar mid-screen during development.
  `[header gtk_layer_set_anchor; repo script:475-481 + docstring]`
- `set_exclusive_zone(-1)`: "has no effect unless the surface is anchored
  to an edge" (header); it requests the compositor keep other surfaces out
  of the zone, default 0, and `auto_exclusive_zone_enable` would tie it to
  window+margin (gtk-layer-shell-specific, not protocol). The script uses
  -1 so the bounds are the **full monitor box** instead of the
  reserved-subtracted usable area — with 0 the margins would be relative
  to the usable area and the bar would drift with whatever else reserves
  space on the monitor. `[header set_exclusive_zone/auto_exclusive_zone;
  repo script:465-471]`
- `set_monitor(window, monitor)` when the tracked window's center moves to
  another monitor; `set_margin(Edge.LEFT/TOP, window_pos - monitor_origin)`
  places the bar exactly above its window; because margins are unclamped,
  a window dragged off-screen takes its bar with it and the compositor
  clips what hangs off the monitor (like a window frame in a traditional
  DE). `[header set_margin; repo script:528-551]`

## Repo usage (hypr-float module)

- `hypr-float.sh on|off|toggle|status` manages the companion: `on` starts
  `hypr-float-titlebar.py` (looked up on PATH) via `nohup`, pidfile + log
  in the state dir, idempotent; `off` stops it. Missing binary only warns
  — float mode still works. `[repo hypr-float.sh:21-27,41-43,488-499]`
- The bars track every floating window (mapped, non-hidden, with a class,
  not in true fullscreen state 2); each shows title + minimize/maximize/
  close and is draggable. Actions address the bar's own window by
  `address:0x...` over raw Hyprland IPC (`.socket.sock` commands,
  `.socket2.sock` events, 100 ms `clients -j` poll) — the IPC protocol
  itself is covered in hyprland.md. `[repo script docstring,279-336]`
- Colors: the matugen template renders `~/.config/hypr-float/colors.css`
  (the generic `@define-color` dump); the script parses it over a dark
  fallback palette and reloads on SIGUSR2. matugen's post_hook fires
  `pkill -f -SIGUSR2 "python3.*hypr-float-titlebar.py"`.
  `[repo script:45-47,90-96,224-236; matugen config.toml.in:94]`
- `modules/hypr-float/module.conf`: `PACKAGES=(python-gobject
  gtk-layer-shell)`, `REQUIRES=(hypr)`, `OPTIONAL=1` (experimental
  Windows-like float mode). `[repo module.conf]`

## Disagreements and gotchas

- **Unpinned gi namespaces load GTK4**: on a dual-toolkit host the first
  unpinned `gi.repository` import wins the newest typelib and the GTK3
  GtkLayerShell import then fails with `'4.0' is already loaded`. Always
  `gi.require_version` first (082 live-verification finding).
  `[repo script:402-419]`
- **Margins are not clamped and may be negative** (Hyprland v0.57.2):
  this is what lets bars follow off-screen windows; do not "fix" it by
  clamping in the view. `[repo script docstring; header]`
- **exclusive zone -1 requires an anchor** (header) — set the anchors
  before relying on the zone.
- **No implicit pointer grab on Wayland**: drag state must be tracked
  manually (BUTTON1_MASK check), as the script does.
- The script quits when the Hyprland event socket closes, so a dead
  compositor never leaves spinning bars. `[repo script:615-625]`

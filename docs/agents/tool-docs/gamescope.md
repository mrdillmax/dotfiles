# Gamescope reference

Verified 2026-12-19 against the installed **gamescope 3.17.1-1**
(`pacman -Q gamescope`; `gamescope --version` prints
`gamescope version 3.17.1 (gcc 16.2.1)`).

Sources, by trust order when they disagree:

- **probe**: live runs in ai-box on 2026-12-18/19 (task 168 notes,
  `.tasks/unverified/168-ui-visual-selfcheck-headless-shots.md`): headless
  sessions, `gamescopectl screenshot` behaviour, frame-presentation gaps.
- **source**: `steamcompmgr.cpp` and `src/Apps/gamescopectl.cpp` from
  ValveSoftware/gamescope master, fetched 2026-12-19. Master may drift
  from 3.17.1; every master line cited here was confirmed empirically
  against 3.17.1 or is marked as source-only.
- **protocol**: https://wayland.app/protocols/gamescope-control, fetched
  2026-12-19 (compatibility table: GameScope 3.17.0 at protocol v7).
- **repo**: `tests/gamescope-render.sh`, `scripts/ui-shot.sh`,
  `tests/AGENTS.md` (harness construction and guards).

There is no `gamescope(1)` or `gamescopectl(1)` man page on the installed
system; `gamescopectl` with no arguments prints version, display info and
bound protocol features. `[probe | 3.17.1 | 2026-12-19]`

Stamp format: `[version | date | source]`, see `INDEX.md`.

## Headless sessions (tests and the shot harness)

- `gamescope --backend headless -W W -H H -R <ready file>` needs no
  `/dev/dri` and no GPU: lavapipe (vulkan-swrast) supplies the CPU Vulkan
  device and llvmpipe renders. `[repo tests/gamescope-render.sh |
  3.17.1 | 2026-12-19]`
- The ready file must exist before launch (gamescope opens it without
  O_CREAT, steamcompmgr.cpp); when ready gamescope writes
  `<nested X display> <wl display name>\n`. The nested X display is not
  always `:0` (ai-box observed `:2`). `[source; probe | 3.17.1 | 2026-12-19]`
- Inside ai-box the session needs `--dev-bind /dev/udmabuf
  /dev/udmabuf`: lavapipe exposes VK_EXT_image_drm_format_modifier only
  with dma-buf support, and gamescope aborts on its cursor texture
  without it. `[repo tests/AGENTS.md | 3.17.1 | 2026-12-19]`
- Pin `__EGL_VENDOR_LIBRARY_FILENAMES` to the mesa EGL vendor
  (`/usr/share/glvnd/egl_vendor.d/50_mesa.json`), or Xwayland crashes
  through libEGL_nvidia inside swrast and takes gamescope down on
  SIGTERM. `[repo tests/gamescope-render.sh | 3.17.1 | 2026-12-19]`
- ai-box has no PipeWire: gamescope logs `pw_context_connect failed` and
  "screen capture won't be available". Unrelated to gamescope_control
  capture, which works anyway. `[probe | 3.17.1 | 2026-12-19]`

## Capture: gamescopectl screenshot

- `gamescopectl screenshot <path> [type]` captures through the private
  `gamescope_control` protocol (`take_screenshot`, since protocol v3;
  GameScope 3.17.0 sits at protocol v7 in the compatibility table).
  `[protocol | 3.17.1 | 2026-12-19]`
- Environment: `GAMESCOPE_WAYLAND_DISPLAY` names the wl display from the
  ready file (gamescopectl falls back to `gamescope-0`, and without a
  live session prints `Failed to open GAMESCOPE_WAYLAND_DISPLAY.` even
  for `--help`), plus the private `XDG_RUNTIME_DIR` the session used.
  `[source gamescopectl.cpp; probe | 3.17.1 | 2026-12-19]`
- **Asynchronous**: the request is queued (steamcompmgr.cpp `cc_screenshot`)
  and gamescope writes the PNG server-side on the next *presented* frame;
  gamescopectl exits 0 before the file exists. Poll for the file instead
  of checking right after the exit (`scripts/ui-shot.sh` polls 10s;
  measured 104ms with an animating client, minutes in a stalled case).
  `[source steamcompmgr.cpp:1605,3838; probe | 3.17.1 | 2026-12-19]`
- Types (third argument): 1 `base_plane_only` (game window only, at the
  window's render size), 2 `all_real_layers`, 3 `full_composition`,
  4 `screen_buffer` (the on-screen buffer). Observed: 1 and 4 both
  capture the game window's surface; layer-shell surfaces are absent
  from the presented buffer. `[probe | 3.17.1 | 2026-12-19]`
- The path extension selects the format (`.png` -> XRGB8888; also
  `.avif` and `.bin.nv12`); anything else logs `Unsupported extension
  for a screenshot` server-side. `[source steamcompmgr.cpp | 3.17.1]`

## Protocol gaps (recorded, not retried)

- No `wlr-screencopy-unstable-v1`: grim and wf-recorder fail under a
  gamescope session with "compositor doesn't support the screen capture
  protocol". `[probe 2026-12-18, task 168]`
- No `zxdg_output_manager_v1`: waybar 0.16 dies at startup with
  `Failed to acquire required resources.`; `tests/gamescope-render.sh`
  attempts waybar and records exactly this exit.
  `[repo tests/gamescope-render.sh; probe | 3.17.1 | 2026-12-19]`
- **No frames without an xdg-toplevel window**: the present path — and
  with it the queued screenshot — is gated on painted layers
  (`bValidContents = frameInfo.layers.count() > 0` ahead of
  `ProcessPendingScreenshot`, steamcompmgr.cpp master lines 3606/3702/
  3838). A session whose only clients are layer-shell presents zero
  frames: a rofi-wayland-only session produced no screenshot in 15s even
  with the request queued before the client map and `debug_force_repaint`
  kicks, and adding es2gears_wayland made captures immediate. Consequence:
  the layer-shell UI stack (rofi, waybar, hyprlock on their Wayland
  backends) cannot be visually self-checked under gamescope headless; use
  property-level checks — module order in `config.jsonc`, margins in
  `style.css`, rasi selectors — and name the gap in the report.
  `[source steamcompmgr.cpp master; probe | 3.17.1 | 2026-12-19]`
- gamescope advertises `zwlr_layer_shell_v1` (layer-shell clients start)
  yet composites none of them headless. `[binary strings; probe |
  3.17.1 | 2026-12-19]`
- X11-backend workaround observed but dead: rofi through Xwayland
  (`DISPLAY` = the ready file's first field) does present frames and
  captures the client's window surface, but the content is a uniform
  colour — rofi draws nothing into it. Recorded, not retried.
  `[probe | 3.17.1 | 2026-12-19]`

## Re-check on gamescope upgrades

The gaps above are protocol advertisement and frame gating, not client
bugs: after a gamescope upgrade re-run `tests/gamescope-render.sh` and
`scripts/ui-shot.sh` (es2gears anchor), re-check a layer-shell client
capture before trusting this file, and update the known-gap branch of
`tests/gamescope-render.sh` in the same change.
`[2026-12-19 | task 168]`

# UI changes get a visual self-check from headless shots

The agent has no eyes for rendered UI today: it reports layout/color changes
and the user finds mistakes by sending screenshots. ai-box can render real
clients headless (tests/gamescope-render.sh) and gamescope 3.17 exposes its
own capture protocol (gamescope_control, take_screenshot since protocol v3;
the compat table lists GameScope 3.17.0 at v7), so a composited frame can be
written to a PNG and read back.

Findings from the 2026-12-18 probe (recorded so the next session does not
re-derive them):

- `grim` under the gamescope session fails: "compositor doesn't support the
  screen capture protocol" — gamescope does not implement
  wlr-screencopy-unstable-v1. Do not retry grim/wf-recorder there.
- `gamescopectl screenshot <path>` works (gamescope 3.17.1, /usr/bin): it
  needs `GAMESCOPE_WAYLAND_DISPLAY` set to the wl display name (second field
  of the gamescope `-R` ready file), the private `XDG_RUNTIME_DIR`, and the
  same `env -i` + mesa vendor pin as tests/gamescope-render.sh. gamescope
  writes the file server-side; an es2gears frame was captured and visually
  read back by the agent (three gears on a transparent background).
- waybar 0.16 needs zxdg_output_manager_v1, which gamescope 3.17.1 does not
  advertise (the INFO line of tests/gamescope-render.sh): waybar pixels stay
  unreachable in ai-box until gamescope ships the protocol. Property-level
  checks (module order in config.jsonc, margins in style.css) remain the
  fallback for waybar layout.

Goal: for UI tasks the agent reviews the rendered result itself before
reporting, via a harness that stages repo configs, runs the client in a
private headless gamescope session and captures a PNG.

- [x] Harness script (scripts/ or tests/): arg = client command + repo config
      tree to stage; private XDG_RUNTIME_DIR, `env -i`, mesa vendor pin,
      /dev/udmabuf and gamescope guards that skip green when missing (same
      pattern as tests/gamescope-render.sh); wait for the ready file; launch
      the client; `gamescopectl screenshot` to a printed path; tear down.
- [x] Workflow rule: UI tasks (waybar, rofi, hyprlock, control-center menus)
      require the agent to read the shot before reporting and to name in the
      report which client was seen; record the rule where UI task guidance
      lives (docs/agents/task-files.md or AGENTS.md workflow section).
- [x] Document the waybar/zxdg_output_manager_v1 gap in docs/agents/tool-docs/
      (stamped entry per tests/tool-docs.sh) with the property-level
      fallback and a re-check note for gamescope upgrades.
- [x] Mutation check per tests/AGENTS.md: capture against a dead session ->
      harness fails; against a live private session -> PNG exists and is
      non-empty. Record red/green in notes.
- [x] make lint + matching test; code-review; commit; move to unverified.

---
date: 2026-12-19
commit: `44b1d0f`
files: `scripts/ui-shot.sh tests/ui-shot.sh`
check: 1. ./tests/run.sh ui-shot -> 3 passed, 0 failed (skips green when the headless prerequisites are missing).
  2. scripts/ui-shot.sh --settle 2 - -- es2gears_wayland prints SHOT <path>; open that PNG: three gears on a transparent background (a host without the prerequisites prints one SKIP line instead - the harness working as documented).
  3. scripts/ui-shot.sh modules/rofi/.config/rofi -- rofi -show run fails within ~10s with the documented layer-shell capture-timeout FAIL; property-level checks remain the fallback for the rofi/waybar/hyprlock stack.
notes: Design (2026-12-19): harness ships as scripts/ui-shot.sh (scripts/ per task spec), test tests/ui-shot.sh; interface ui-shot.sh [--size WxH] [--settle SECS] CONFIG_DIR -- CLIENT..., CONFIG_DIR staged as ~/.config/<basename>, '-' = no staging. Output contract: 'SHOT <abs path>' stdout on success (workdir kept for the agent to read), 'SKIP <reason>' exit 0 on missing guards (same set as tests/gamescope-render.sh: gamescope+gamescopectl, lvp ICD, mesa vendor, writable /dev/udmabuf), FAIL on stderr + rc 1 otherwise (workdir removed). env -i passes the caller PATH through (tests stub gamescope/gamescopectl/clients through it); HOME/XDG_RUNTIME_DIR/WAYLAND_DISPLAY/mesa pin stay private. Capture: gamescopectl screenshot <path> with GAMESCOPE_WAYLAND_DISPLAY=<wl display from -R ready file> (probe 2026-12-18, task body). Rofi/waybar palette stubs (matugen output absent from repo) mirror gamescope-render.sh; kept as a copy per tasks 127-129 dedup decision, gamescope-render.sh untouched. Test cases: dead session (stub gamescope exits -> rc 1), lying capture (stub gamescopectl exit 0 writes nothing -> rc 1; mutation target: drop the -s shot check), live session (real gamescope + es2gears + fixture rasi tree -> SHOT line, PNG magic, staged colors.rasi stub). Waybar gap doc: new section in docs/agents/tool-docs/waybar.md + INDEX row (git-ignored, never staged). Workflow rule: root AGENTS.md Testing-section bullet, canonical place; task 175 (todo) points there for the attach-to-report rule.
  Probe 2026-12-19 (this session): (1) capture is asynchronous — gamescopectl screenshot queues the request (steamcompmgr.cpp cc_screenshot) and gamescope writes the PNG on the next presented frame; measured 104ms with an animating client, minutes in a stalled case; the harness now polls 10s instead of checking right after the exit (first test run caught this). (2) Frame-presentation gap: headless gamescope presents NO frames in a session without an xdg-toplevel window — Present (and with it ProcessPendingScreenshot) is gated by bValidContents = frameInfo.layers.count() > 0 (steamcompmgr.cpp:3606,3702,3838, master); rofi-wayland-only session produced no screenshot in 15s even with the request queued before the client map and debug_force_repaint kicks; adding es2gears_wayland made captures immediate. Affects every layer-shell client (rofi, waybar, hyprlock wayland backends): their pixels are unreachable, same class as the waybar zxdg-output gap. both4.png (screen_buffer with rofi running) showed gears only — layer surfaces are absent from the presented buffer entirely. (3) X11-backend workaround (rofi via Xwayland, DISPLAY = first field of the -R ready file; note Xwayland lands on :2 here, not :0): frames present and the client window surface is captured (620x612) but the content is a uniform colour (magick: uniq=1) — rofi draws nothing into it; dead end for now, recorded not retried. (4) gamescope 3.17.1 advertises zwlr_layer_shell_v1 (rofi starts) yet composites nothing headless. Test baseline green 3/3 on this host, make lint ok. ImageMagick (identify/magick/import) is available for PNG inspection; import -window root fails against the gamescope X server. Harness scope decision: capture verified for xdg-toplevel Wayland clients (es2gears); layer-shell UI stack falls back to property-level checks, gap documented in a new docs/agents/tool-docs/gamescope.md + pointers from waybar/rofi/hyprlock docs.
  Docs/rules landed (git-ignored, never staged): new docs/agents/tool-docs/gamescope.md (stamped per tests/tool-docs.sh: headless session guards, async capture + types, protocol gaps incl. the frame-presentation gap, upgrade re-check note); sections in waybar.md/rofi.md/hyprlock.md point to it; INDEX.md row added; tests/tool-docs.sh green 3/3. Workflow rule recorded as a Testing-section bullet in root AGENTS.md (canonical place; task 175's attach-to-report rule points here). Harness re-verified green 3/3 after the capture-timeout message edit; probe leftovers (gamescope sessions, temp dirs) cleaned.
  Mutation check (Check subagent, 2026-12-19): replaced the shot-file polling block in scripts/ui-shot.sh with 'true' -> tests/ui-shot.sh RED exactly on the target case: 'FAIL lying capture: expected a FAIL and no SHOT (rc=0, ... SHOT ...)'; live session also went red via the expected post-exit -s race (reported, not fixed); dead session stayed green. Restored byte-identical from a cp copy (cmp clean, trailing newline kept), re-run 3 passed 0 failed rc=0, no tracked file touched. Red/green recorded as tests/AGENTS.md requires.
  Code review 2026-12-19 (two subagents, sequential per repo rule): Standards 5 findings, all fixed — dead-session case now also gates on gamescopectl presence (the harness guard skips green without it, so the case false-failed on such hosts); stubs log their invocations and the cases assert they fired (tests/AGENTS.md Conventions); the live case finds the staged colors.rasi by name/path instead of hard-coding the harness-private HOME layout; ${2:?} exited 127 against the documented rc 2, replaced with explicit checks exiting 2; INFO diagnostics moved to stderr so stdout on success carries exactly the SHOT line per the contract. Spec 1 finding, fixed — waybar/rofi/hyprlock docs and the harness header quoted a 'SKIP/timeout line' as the report gap statement, but waybar fails during settle (dead client, before any capture) and rofi/hyprlock fail on the 10s capture timeout; the wording now names the actual FAIL lines. After fixes: shellcheck clean, tests 3/3, tool-docs 3/3, make lint ok.

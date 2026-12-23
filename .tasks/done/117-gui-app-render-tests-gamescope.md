# GUI app render tests under headless gamescope

GTK apps (rofi, waybar) currently have no render coverage: the sandbox note
says they have no headless render path, so their behavior is only checked
through stubs. gamescope's headless backend disproves that for the sandbox —
it runs a private wlserver on llvmpipe with no GPU and no device grant, and
GUI clients render under it.

Goal: a test harness that starts headless gamescope with a private runtime
dir, runs a GUI app against its socket, and asserts the app comes up and
stays up — starting with rofi and a GL app, then waybar.

- [x] Build the harness per the verified invocation below: private
      `XDG_RUNTIME_DIR` (mktemp), unset the sandbox's pre-set
      `WAYLAND_DISPLAY`, start `gamescope --backend headless`, wait for the
      wlserver socket, run the app as an external client with
      `WAYLAND_DISPLAY=<socket>`, assert liveness/output, tear down cleanly.
      Use `-R/--ready-fd` for readiness instead of sleep races.
- [x] First tests: `rofi -show run` and `es2gears_wayland` (both verified to
      run 2026-12-11), then attempt waybar with the repo config; record which
      repo apps pass and which hit protocol gaps.
- [x] Triage the known gaps per app and record the verdict: missing
      wlr-foreign-toplevel-management (rofi Window mode), Xwayland segfault
      (X11 app coverage), the startup vkAllocateMemory/DRM-FD errors. A gap
      is acceptable when it does not touch what the test asserts.
- [x] Mutation-check every new test per tests/AGENTS.md (break the app
      config once, confirm red, restore, confirm green).
- [x] Update the AGENTS.md Sandbox section and tests/AGENTS.md: the "GTK apps
      have no headless render path" claim is stale for the gamescope-tested
      subset — reword per writing-for-agents, keeping the live-session rule.

---
date: 2026-12-20
commit: `ee410fe`
files: `tests/gamescope-render.sh`
check: make lint; ./tests/run.sh gamescope (6 passed live, 1 skip in bwrap without udmabuf); bash tests/gamescope-render.sh in bwrap with /dev/udmabuf (6 passed)
done: tests/gamescope-render.sh: headless gamescope harness (private rt, -R ready-file, llvmpipe/vulkan-swrast) with liveness tests for rofi and es2gears_wayland, waybar attempted and recorded as a skip (missing zxdg_output_manager_v1), clean SIGTERM teardown, skip when /dev/udmabuf unavailable. AGENTS.md + tests/AGENTS.md sandbox notes reworded. 6/6 live and in ai-box, lint ok, mutation-checked.
notes: User suggestion (gamescope), verified live in the sandbox
  2026-12-11 after the user installed vulkan-swrast. VERIFIED FACTS:
  (1) vulkan-swrast 26.3.1 (lavapipe) gives the sandbox a CPU Vulkan device
  (vulkaninfo: llvmpipe, PHYSICAL_DEVICE_TYPE_CPU); the nvidia ICD fails to
  load and the loader ignores it — harmless. (2) gamescope 3.17.1
  `--backend headless -W 640 -H 480` selects llvmpipe, creates the headless
  wlserver backend and serves the socket `gamescope-0` inside
  XDG_RUNTIME_DIR (NOT wayland-N — probe with that name). (3) wl-copy
  round-trip works against it. (4) es2gears_wayland renders (ran to timeout,
  no errors). (5) `rofi -show run` runs (GTK comes up; warning: compositor
  lacks wlr-foreign-toplevel-management, so rofi Window mode is unavailable).
  SANDBOX GOTCHAS: the environment pre-sets WAYLAND_DISPLAY=wayland-1 with no
  socket behind it — unset it before starting gamescope; XDG_RUNTIME_DIR is a
  shared /tmp/xdg-runtime — use a private mktemp dir; Xwayland segfaults
  (signal 11), gamescope logs "Xwayland startup failed, not setting up xwm"
  and continues; the game-command child never launches (gamescope blocks
  before exec — the harness does not need child mode, clients connect
  directly, but investigate if child mode is ever wanted); startup prints
  vkAllocateMemory (-2) and "Failed to get DRM FD from renderer" (llvmpipe
  has no DRM FD) — non-fatal so far. Companion to 116, not a substitute:
  gamescope does not load hyprland.lua and has no hyprctl, so the Hyprland
  config smoke test stays on the render-node path there. Relation to 055:
  its control-center rofi gap is about argument assertions (stubs stay the
  right tool); this task adds the render dimension the stubs cannot see.
  FINDINGS 2026-12-14 (gamescope 3.17.1 source, ValveSoftware/gamescope tag
  3.17.1, read on GitHub): (6) `-R/--ready-fd` takes a FILE PATH, not an fd
  number: steamcompmgr.cpp does `open(optarg, O_WRONLY | O_CLOEXEC)` (no
  O_CREAT), so an fd-number style `-R 3` or a missing file silently disables
  the notification. When the session is ready (after wlserver init, before
  the main loop) gamescope dprintf's "<nested X display> <wl display name>\n"
  into it — the harness reads the socket name from the last token instead of
  hardcoding gamescope-0. (7) wlserver.cpp names the socket `gamescope-%d`
  before `wl_display_add_socket`, so the second ready token is the socket
  name; the wlserver also creates wlr_layer_shell_v1 at init (waybar's
  layer-shell has a protocol path — liveness to verify live). (8) Probe
  2026-12-14: private rt dir gets gamescope-0, gamescope-0.lock,
  gamescope-0-ei, gamescope-0-ei.lock, gamescope-limiter-XXXXXXXX; SIGTERM
  exits gamescope rc=143 (clean). (9) The Xwayland segfault backtrace runs
  through libEGL_nvidia inside swrast_dri — same known non-fatal gap;
  gamescope continues ("Xwayland startup failed, not setting up xwm").
  (10) `rofi --version` HANGS in the sandbox with no compositor — guards
  must use `command -v` only, never a version probe. (11) catalog.tsv ships
  gamescope but not vulkan-swrast or es2gears — the test needs skip guards
  for the software Vulkan ICD (lvp_icd.json) and per-app binaries.
  Installed here: rofi 2.1.2-1, waybar 0.16.0-3, mesa/vulkan-swrast 26.3.1-3.
  PROBE 2026-12-15 (harness mechanics re-run): the -R file gets
  ":1 gamescope-0" (two tokens; the socket is the last token); SIGTERM
  exits gamescope rc=0; es2gears_wayland and `rofi -show run` stay alive
  to the timeout (rc=124). WAYBAR CANNOT RUN under gamescope 3.17.1:
  waybar 0.16.0 Client::bindInterfaces throws "Failed to acquire required
  resources." when zxdg_output_manager_v1 is missing (client.cpp 0.16.0,
  lines 292-299). A wl_registry dump shows gamescope advertises
  zwlr_layer_shell_v1 v4 but no zxdg_output_manager_v1; the repo waybar
  config also imports the matugen-generated colors.css. Verdict: waybar
  stays a recorded skip with that gap as the reason.
  PLAN 2026-12-15: (a) tests/gamescope-render.sh — guards (gamescope,
  lvp_icd.json, per-app binaries), private rt + ready-fd wait, liveness
  for es2gears_wayland and rofi, waybar skip with the xdg-output reason,
  clean SIGTERM teardown; (b) reword the Sandbox section in AGENTS.md and
  the "no render path" line in tests/AGENTS.md; (c) mutation check (bogus
  WAYLAND_DISPLAY must turn the liveness check red) recorded here; (d)
  make lint + ./tests/run.sh gamescope.
  MUTATION 2026-12-15: `GAMESCOPE_RENDER_BOGUS_SOCKET=1 bash
  tests/gamescope-render.sh` → "2 passed, 2 failed" (both client liveness
  checks red, "Could not connect to the Wayland compositor"); unset → 6
  passed, 0 failed. The clean shutdown also needs
  __EGL_VENDOR_LIBRARY_FILENAMES pinned to 50_mesa.json: without it
  Xwayland crashes through libEGL_nvidia and gamescope exits 139 on
  SIGTERM (3/3 runs); with it rc=0 and no Xwayland failure line.
  BASELINE 2026-12-15 (live host, not ai-box, full ./tests/run.sh): 68
  files, 1007 passed, 2 failed — tests/greeter.sh ("greeter.lua: STARTS 0
  marker=") and tests/hypr-headless.sh (Hyprland "CBackend::create()
  failed"; the test targets ai-box's render-only node). Neither touches
  this change (no shared files); target test green 6/6, make lint ok.
  REVIEW 2026-12-15 (code-review agents): fixed a false-green in
  run_client (a client exiting 0 counted as "stayed up"; now any self-exit
  fails) and replaced the waybar skip with a real attempt — exit with
  "Failed to acquire required resources." is recorded as the known
  xdg-output gap, any other exit or a start is handled honestly. The
  docs no longer duplicate: root keeps the capability note,
  tests/AGENTS.md keeps the mechanics. Dropped the test-only
  GAMESCOPE_RENDER_BOGUS_SOCKET knob; mutation now edits a copy.
  MUTATION 2026-12-15 (on copies, original restored): (a) `run_client true
  3 true` → "FAIL true exited on its own (rc=0)", proving the clean-exit
  fix; (b) WAYLAND_DISPLAY="gamescope-does-not-exist" → both clients FAIL
  rc=1. Breaking the staged rofi theme (garbage syntax appended to
  launcher.rasi) leaves rofi up (rc=124), so a config mutation cannot turn
  this test red — recorded dead end, hence the socket mutation.
  CHECKS: make lint ok; ./tests/run.sh gamescope 6 passed.
  AI-BOX 2026-12-15 (user asked whether ai-box needs a change): the test
  FAILED inside a bwrap sandbox mimicking ai-box — gamescope aborted with
  "vkAllocateMemory failed (-2)" then "MouseCursor::getTexture(): Assertion
  `m_texture` failed", and logged "physical device does not support DRM
  format modifiers". Bisected: /dev/dri does NOT matter (binding it does
  not help); the missing piece is /dev/udmabuf. lavapipe exposes
  VK_EXT_image_drm_format_modifier only with dma-buf support, so without
  udmabuf gamescope cannot allocate its cursor texture. `--dev-bind
  /dev/udmabuf /dev/udmabuf` makes the full test green in bwrap (6 passed);
  /dev/dma_heap is not needed (0600 root, unopenable). The harness now
  skips green when /dev/udmabuf is not writable (with a message) instead
  of failing the assertion. ai-box needs one line in its bwrap args; the
  script lives at ~/.local/bin/ai-box (host, outside the repo).

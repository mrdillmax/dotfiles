# Headless Hyprland smoke tests in the sandbox

`Hyprland --verify-config` only parses the config; startup errors Hyprland
would show on screen (plugin ABI mismatches, Lua runtime errors, rule
conflicts) stay invisible until the user sees them live. Headless Hyprland on
a render node closes that gap.

Goal: a test that starts the real Hyprland against the repo's rendered config
inside the sandbox, asserts it comes up and answers hyprctl, and skips
gracefully where no render node is available.

- [x] Verify the mechanism against the real tools before building: the
      installed Hyprland 0.57 (`--help`, man/wiki, a real invocation once a
      node is reachable), not search snippets. Key claim to confirm:
      `AQ_NO_KMS_REQUIREMENT=1` + a render-only node starts Hyprland with a
      `HEADLESS-0` output (Hyprland wiki "Virtual-GPU").
- [x] Write the harness as a test file per the tests/AGENTS.md pattern:
      detect a usable render node; skip with a note when none exists (like
      the lua-missing skips); start Hyprland on a private config tree and a
      private socket; assert the process stays up, `hyprctl version` /
      `hyprctl monitors` answer, and the config's Lua evaluates without
      errors; tear down cleanly.
- [x] Keep the live session out of reach: the harness runs Hyprland with its
      own `XDG_RUNTIME_DIR`/socket and never uses the host
      `WAYLAND_DISPLAY`/`HYPRLAND_INSTANCE_SIGNATURE`; it fails closed when a
      live session is reachable but the private compositor cannot start
      (omarchy `test/headless` precedent).
- [x] Mutation-check it: break the repo config once, confirm the test goes
      red (or reports the skip path when no node is reachable — record
      which), restore, confirm green.
- [x] Document the prerequisite: the AGENTS.md Sandbox section and
      tests/AGENTS.md gain the exact ai-box access the harness needs (render
      node only, software rendering), and that ai-box itself is a host script
      the user adjusts — the repo ships the harness plus its skip path.

---
date: 2026-12-20
commit: `920156d`
files: `tests/hypr-headless.sh`
check: Bind-mount a render node read-write into ai-box (e.g. /dev/dri/renderD128), then ./tests/run.sh hypr-headless must go from skip to live green: Hyprland starts on the node, hyprctl version/monitors answer, configerrors empty, clean SIGTERM shutdown; without the mount it stays skip-green. No install.sh step needed.
done: Harness shipped (920156d) and device grant verified live: the new ai-box rw-binds /dev/dri, the harness sees renderD128, reads its sysfs driver (nvidia) and skips green with the reason — the final state on this GTX 1060 host (no open-driver GPU; nvidia-drm has no software path, task 162). Live green (startup, hyprctl answers, configerrors empty) stays pending until run on an open-driver host; skip path, fail-closed detection and all mutation scenarios verified. User confirmed 2026-12-20.
notes: Follow-up to the test audit (053-055): the visual/compositor checks
  deferred to live verification are the ones this harness can absorb. Order
  after 054-055 (same tests/ area). Host-side prerequisite: ai-box is a host
  script outside the repo, so the device grant is the user's call; the task
  is useful before that grant (skip path) and only goes red-green live after
  it. PRIOR ART (2026-12-11 websearch, verify against the installed versions
  before trusting): (1) Hyprland wiki "Virtual-GPU" — `AQ_NO_KMS_REQUIREMENT=1`
  lets Hyprland run on a render-only node and creates `HEADLESS-0`
  1920x1080@60; capture via grim over zwlr_screencopy_v1. (2) Omarchy issue
  #14890 (Oct 2026) — vkms + seatd + llvmpipe + grim + OCR acceptance PoC on
  GPU-less cloud runners, ~1.5-2s per test; but vkms has no render node and
  Hyprland then starts yet paints nothing (omarchy-docker RESEARCH.md §12),
  so the real GPU's renderD128 beats vkms on this machine. (3) WallForge
  acceptance report (Dec 2026) — Hyprland 0.57.2 ran in a container with
  /dev/dri/renderD128 mounted and LIBGL_ALWAYS_SOFTWARE=1 (llvmpipe), nested
  backend; proves the version + software-GL combination. (4) Fallback with no
  node at all: aquamarine-swrender (Oct 2026, unofficial patches, not
  upstream) runs Hyprland with no /dev/dri via shm allocator + surfaceless
  EGL on llvmpipe — only if granting a node turns out impossible. Extension
  idea (separate follow-up task once the harness works): launch GTK apps
  (waybar, rofi) under the headless compositor and pixel/OCR-check the
  render — the user's "test any GUI app" direction.
  GAMESCOPE FINDINGS (2026-12-11, user suggestion, verified in sandbox): gamescope 3.17.1 is installed and has --backend headless ('no window, no DRM output'; source analysis: needs neither a logind/DRM session nor a windowed swapchain — a private wlserver meant for CI). In the sandbox it currently aborts: vkCreateInstance failed (VkResult -9) — gamescope composites via Vulkan and this machine has only the nvidia ICD (no /dev/nvidia*, no /dev/dri in the sandbox). Fix path: host package vulkan-swrast (Arch lavapipe; ICD name lvp_icd*.json — list /usr/share/vulkan/icd.d/ after install), possibly forced via VK_DRIVER_FILES; UNVERIFIED — retest a real invocation after the install. Role split: gamescope fits the GUI-app render extension (private Wayland socket; possibly no device grant at all, only a package), but it cannot test the Hyprland config (no hyprland.lua, no hyprctl) — that stays on the render-node path above.
  UPDATE (2026-12-11): the gamescope GUI-app direction moved to task 117 (personal/todo/117-gui-app-render-tests-gamescope.md) and is now VERIFIED working in the sandbox after the user installed vulkan-swrast (llvmpipe CPU Vulkan; gamescope headless serves the gamescope-0 socket; es2gears and rofi run under it). This task's Hyprland-config smoke test is unaffected: gamescope does not load hyprland.lua, so the render-node path here still stands.
  BUILD NOTES (2026-12-14, mechanism verification against installed 0.57.2):
  (a) SANDBOX REALITY (empirical): no /dev/dri at all; `Hyprland` under a private
  XDG_RUNTIME_DIR prints the splash then aborts: "CBackend::create() failed!"
  (SIGABRT, rc=134). The skip path is the sandbox truth until the device grant.
  (b) AQ_NO_KMS_REQUIREMENT verified in three sources: string in the installed
  /usr/lib/libaquamarine.so.15; wiki.hypr.land/configuring/extra/virtual-gpu
  (updated 2026-12-03: render-only node becomes a candidate; headless output
  1920x1080@60); aquamarine PR #255 (merged 2026-05-15).
  (c) Hyprland v0.57.2 source (tarball): backends — HEADLESS MANDATORY, DRM
  IF_AVAILABLE, nested WAYLAND FALLBACK (Compositor.cpp initServer). The headless
  backend creates no output by itself (Headless.cpp start() is a no-op); outputs
  appear via FallbackState ("FALLBACK" output on launch timeout, FallbackState.cpp)
  or `hyprctl output create`. Could NOT reproduce the wiki's "HEADLESS-0" auto-name
  from 0.57.2 source, so the harness asserts "monitors answers with >=1 output"
  (name-agnostic) and prints nothing about the name; tighten after the first live run.
  (d) Instance/socket/log (source): Hyprland always generates its own signature
  <commit>_<epoch>_<rand>, overwriting HYPRLAND_INSTANCE_SIGNATURE (Compositor.cpp);
  instance dir = $XDG_RUNTIME_DIR/hypr/<sig>/ with .socket.sock (hyprctl s1),
  .socket2.sock, hyprland.log (Logger.cpp initIS). hyprctl needs XDG_RUNTIME_DIR +
  HYPRLAND_INSTANCE_SIGNATURE=<instance dir name>. Wayland socket: wayland-1..32
  under XDG_RUNTIME_DIR (private dir -> wayland-1). XDG_RUNTIME_DIR must be set and
  non-empty (bails on "/hypr"); non-/run/user path only warns.
  (e) Config Lua errors do NOT kill startup: they land in m_errors -> `hyprctl
  configerrors`; if no binds registered, emergency mode trips (ConfigManager.cpp
  postConfigReload + Emergency.hpp). So "Lua evaluates cleanly" == configerrors empty.
  (f) HYPRLAND_NO_CRASHREPORTER=1 suppresses the crash-reporter mkdir/core noise
  (Compositor.cpp initServer checks it).
  (g) Config tree: only hyprland.lua + look-and-feel.lua ship under
  modules/hypr/home/.config/hypr/; monitors.lua, colors.lua, control-center.lua,
  osd.lua, nightlight.lua, recorder.lua, emoji.lua, lid.lua, hypr-float.lua,
  greeter.lua, input.lua are all pcall-optional (missing file = designed fallback).
  split-monitor-workspaces is NOT vendored (lib/install.sh symlinks an installed
  plugin), so the plugin-ABI class of errors is out of the harness's reach.
  (h) Harness: tests/hypr-headless.sh. Node dir overridable via HYPR_SMOKE_DRM_DIR
  (default /dev/dri) so the mutation check can inject a fake node and exercise the
  fail-closed RED path (compositor cannot start -> FAIL, never skip) without a grant.
  Live session isolation: child runs under env -i (no host WAYLAND_DISPLAY /
  HYPRLAND_INSTANCE_SIGNATURE) + private XDG_RUNTIME_DIR; the leaked
  /tmp/xdg-runtime/wayland-1 socket is never referenced.
  MUTATION RESULTS (2026-12-14): (1) fake render node via HYPR_SMOKE_DRM_DIR
  (plain file) -> RED: Hyprland aborts "CBackend::create() failed!", harness
  fails closed with log tails, rc=1 (the fail-closed path works without a
  grant). (2) Stubbed compositor/hyprctl (harness-level, throwaway): healthy
  stub -> 8 passed green; configerrors answering an error -> RED on the Lua
  gate; monitors answering [] -> RED on the outputs gate. (3) Broken repo
  config (error() appended to hyprland.lua) -> SKIP path green in the sandbox
  (no node); the config-level red is only observable after the node grant
  (then: Lua error -> configerrors non-empty -> RED, per scenario 2). Restored
  from a pre-mutation copy, diff-verified identical incl. trailing newline.
  SUITE BASELINE (2026-12-14): make lint ok; ./tests/run.sh 67 files,
  1003 passed, 0 failed (hypr-headless.sh auto-detected, skips green).
  REVIEW (2026-12-14): code-review subagents (Standards/Spec) reported: no
  hard violations, no missing/partial requirements, no scope creep. Two
  judgement items fixed: (1) premature pass — the launch line fired before
  any liveness check, now an uncounted INFO printf; (2) the monitors gate
  could false-red on a healthy run if the output appears only after the
  socket (fallback-output launch timer, FallbackState.cpp) — it now retries
  while the list is empty (10s deadline) and fails only when a healthy
  compositor never ends up with one. Standards question answered from
  source: the nested backend calls wl_display_connect(nullptr)
  (aquamarine Wayland.cpp:100), so with WAYLAND_DISPLAY unset and a private
  XDG_RUNTIME_DIR it finds no socket — the isolation claim holds. Re-verified
  after the fixes: shellcheck/bash -n clean; skip path green; stub healthy
  7 passed; stub [] -> RED (10s retry); stub config error -> RED; full suite
  67 files, 1003 passed, 0 failed; make lint ok. Trailing newline fixed
  (style.sh green).

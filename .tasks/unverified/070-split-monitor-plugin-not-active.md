# split-monitor-workspaces: plugin variant not active on desktop

During live verification of 062 the user installed the plugin variant
(`modules/split-monitor-workspaces`), removed the native variant
(`modules/workspaces-split`), and reports nothing works as expected
("нічого не працює"). Live evidence:

- `~/.config/hypr/plugins/split-monitor-workspaces` symlink exists, so
  `use_plugin` in hyprland.lua is true.
- `hyprctl configerrors` is empty, yet `hyprctl plugin list` shows
  "no plugins loaded" (Lua plugins are required via config, so the list
  is expected to be empty — not evidence either way).

The earlier conclusion "plugin loads because configerrors is empty" is
not proven; per-monitor workspace splitting may be silently inactive.

RESOLVED (diagnosis, evidence in notes): the plugin is NOT active.
hyprland.lua's `os.execute('test -d ...') == 0` detection is always
false under Hyprland 0.57.2 — its Lua is 5.5, where os.execute never
returns a bare 0, and inside Hyprland it fails outright (ECHILD). So
variant A never runs and the plugin never loads. The require path
itself is fine (Hyprland adds the config dir to package.path) and the
setup ordering is fine (config loads before monitors are added).

- [x] Reproduce the mechanism: red loop `/tmp/opencode/smw-probe/probe.sh`
      (plus probe2-4.sh) — detection is false with the plugin present;
      the fixed detection loads the plugin under real `--verify-config`.
      Live key behaviour defers to the unverified check (no live session
      in the sandbox).
- [x] Inspect the require path: resolves via Hyprland's package.path
      entry for the config dir (`?/init.lua`), any CWD; `smw.setup()`
      runs at config load, before monitors are added (Hyprland v0.57.2
      Compositor.cpp: config in STAGE_PRIORITY, outputs added after
      STAGE_LATE) — ordering is not the bug.
- [x] Determine the failing mechanism: os.execute detection (notes 1-4).
- [x] Fix hyprland.lua detection: `pcall(require, ...)` instead of
      os.execute; drop the redundant package.path line.
- [x] tests/ws-binds.sh: remove the os.execute stub that masked the bug;
      drive the variant through package.preload presence instead (and pin
      package.path so the native cases are CWD-proof).
- [x] New real-Hyprland test (command -v guarded): plugin symlink + repo
      hyprland.lua under `--verify-config` shows the plugin's
      "[split-monitor-workspaces] Initializing" line; red before the fix,
      green after; mutation check confirmed red→green for both tests.
- [x] Record how to observe the plugin being active (log grep) in the
      unverified check.

---
date: 2026-12-13
commit: `8999c62`
files: `modules/hypr/home/.config/hypr/hyprland.lua tests/ws-binds.sh tests/split-monitor.sh tests/lua-binds.sh`
check: 1. Full Hyprland restart required — log out and back in. hyprctl reload alone is NOT enough (proven 2026-12-13: a session started before the fix did not re-initialize the plugin on reload). After the restart, check the Hyprland log: grep "split-monitor-workspaces" /run/user/$UID/hypr/*/hyprland.log | tail — expect "Initializing...", "Remapping all monitors" and "Mapping workspaces ... to monitor ..." lines. hyprctl plugin list stays empty by design (Lua plugins loaded via require never appear there).
  2. Workspace switching via the 12 split keys targets the expected monitors (the original repro from the task body).
  3. Optional switch-back: rm ~/.config/hypr/plugins/split-monitor-workspaces, then restart again — no plugin lines are logged and the keys keep working (native variant); a full ./install.sh re-creates the symlink.
notes: Found while closing 062; the user challenged the "plugin loads"
  conclusion (2026-12-07). 062 itself is done (commits 7169443 + 9bc529d
  verified); this task is the follow-up.
  DIAGNOSIS (sandbox, real Hyprland 0.57.2 binary, probe /tmp/opencode/smw-probe/):
  1. Hyprland 0.57.2 links liblua.so.5.5 (PUC Lua 5.5), NOT LuaJIT (ldd + probe 'lua=Lua 5.5 jit=nil'). The tests/ws-binds.sh comment claiming LuaJIT/Lua 5.1 is stale.
  2. In Lua 5.2+ os.execute returns true/nil + reason + code, never bare 0; and inside Hyprland it always FAILS with (nil, 'No child processes', 10) (ECHILD — Hyprland's GLib thread reaps children; same symptom as omarchy issues #7755/#6914). So hyprland.lua's 'os.execute(...) == 0' plugin detection is ALWAYS false, with or without the symlink. use_plugin never true -> variant A never runs -> plugin silently inactive. Red loop: /tmp/opencode/smw-probe/probe.sh prints use_plugin=false with the plugin dir present.
  3. Hyprland prepends the config dir to package.path (probe: '<cfgdir>/?.lua;<cfgdir>/?/init.lua;...'), so require('plugins.split-monitor-workspaces') resolves via ?/init.lua regardless of CWD (verified from CWD=/ too). The manual 'package.path = package.path .. ";./?.lua;./?/init.lua"' line is redundant.
  4. io.open works inside Hyprland Lua (probe). require works. os.execute does not.
  Fix direction: detect the plugin with pcall(require, ...) (or io.open on init.lua) instead of os.execute; keep the fallback. Still to check: whether variant B (monitors.lua pinning) actually works on the user's machine — if it did, 'nothing works' needs another explanation; suspect the dofile(pcall) around monitors.lua swallowing a real error (configerrors stays empty, matches the task evidence).
  5. Setup ordering verified in Hyprland v0.57.2 source (tarball in /tmp/opencode/smw-probe/): config loads at STAGE_PRIORITY (Compositor.cpp:303 initManagers -> Config::mgr()->init()), outputs are added only after STAGE_LATE (Compositor.cpp:456 pendingOutputs loop -> CMonitorStateTracker::add -> CMonitor::onConnect -> monitor.added emitted, Monitor.cpp:381; Lua bridge LuaEventHandler.cpp:106). So smw.setup()'s hl.on('monitor.added') fires for every monitor at startup; monitors.lua ranges are dofile'd before the plugin section. Ordering is NOT the bug.
  6. workspace_rule({monitor=...}) is valid in 0.57.2 (LuaBindingsConfigRules.cpp:198; applied via ensureWorkspacesOnAssignedMonitors on monitor connect). Numeric workspace selectors are accepted (LuaBindingsInternal.cpp:206). probe3: rendered monitors.lua dofile's clean under real Hyprland; repo hyprland.lua --verify-config ok with plugin installed. Variant B's pinning is source-sound.
  7. Observability: Lua print lands in the log file as '[hlPrint] [Lua]' DEBUG lines (Logger.cpp default level LOG_DEBUG; file $XDG_RUNTIME_DIR/hypr/<sig>/hyprland.log; stdout logs off by default, so post-load prints only in the file). probe4 (patched temp copy, fixed detection): '[split-monitor-workspaces] Initializing...' + 'Remapping all monitors' visible, config ok; config.reloaded fires during initial verify load too. User check: grep 'split-monitor-workspaces' /run/user/$UID/hypr/*/hyprland.log after relogin.
  8. tests/ws-binds.sh stubs os.execute -> 0/1 with a stale 'Hyprland embeds LuaJIT (Lua 5.1)' comment — the stub is exactly what masked the bug; removing it is part of the fix.
  9. PLAN (awaiting design approval + interview Q1 on the exact symptom): (a) hyprland.lua: 'local smw_ok, smw = pcall(require, "plugins.split-monitor-workspaces")' replaces the os.execute detection; remove the redundant package.path line; (b) ws-binds.sh: drop the os.execute stub, variants driven by package.preload presence; mutation check red->green; (c) new real-Hyprland test (command -v Hyprland guarded, gestures.sh pattern): temp HOME + real plugin symlink + rendered monitors.lua + repo hyprland.lua -> --verify-config must print the Initializing line; red before fix; (d) unverified check: relogin, 12 keys per monitor + log grep.
  INTERVIEW: Q1=(c) — behaviour was identical to the native variant; the user expected something from the plugin that did not happen. Q2=plan approved (fix detection + ws-binds.sh stub removal + real-Hyprland test + log-grep check). a218f69 made the absolute-target unification deliberate ('one bind loop for both variants'), so identical key behaviour across variants is by design; the plugin's remaining value is pinning + hotplug/reload remapping + observability (log lines). Resolution branch: subtask 3 'document how to observe the difference'.
  USER QUESTION (2026-12-13, mid-implementation): how to switch plugin/native variant after the installer changes? Context: a7f9bb4+104 dropped the selection step (every module installs unconditionally; a full install always re-creates the plugin symlink); 9ca2e37/110 dropped every CLI flag but --dry-run. Design per a7f9bb4: variant = runtime symlink presence at ~/.config/hypr/plugins/split-monitor-workspaces; 'hyprctl reload' (exists in 0.57, src/ipc/s1/Commands.cpp reloadRequest) re-runs detection. Until THIS fix the symlink has no effect (detection always false), so no switch is possible today — this fix is the prerequisite. Persistent toggle UI = task 105 (todo); control-center entries shelling out to removed install.sh flags are broken and owned by task 111 (todo).
  REVIEW + COMMIT (2026-12-13): code-review both axes. Standards: no hard violations; fixed two findings in-diff (stale LuaJIT claim in tests/lua-binds.sh comment; pinned package.path='' in the ws-binds.sh harness for CWD determinism); split-monitor.sh duplication left as-is (suite style). Spec: no missing requirements; removed a stray untracked broken symlink modules/split-monitor-workspaces/plugin/plugin -> /home/<user>/modules/... (created 01:57, likely the user's ln -s experiment with a wrong $PWD) before committing — hard rule 3. Mutation check: detection mutated to a fake module -> both tests red -> restored -> green. Commit 8999c62; pre-commit hook caught a missing final newline in tests/split-monitor.sh (fixed). Full suite 806/0; make check all green.
  USER LIVE FAILURE (2026-12-13): the user ran 'ln -s $PWD/modules/... ~/.config/hypr/plugins/...' + hyprctl reload and reports it did not work; their evidence 'hyprctl plugin list: no plugins loaded' is NOT a failure signal — Lua plugins loaded via require never appear there (already recorded in 062/070). Likely causes: ln -s hit the existing symlink ('File exists') or created a broken link from a wrong $PWD. Gave PWD-safe diagnostics: readlink -f the plugin symlink, test -e .../init.lua, grep smw_ok in ~/.config/hypr/hyprland.lua (live config is a symlink to this working tree, so the fix is live after reload), and the log grep above. Awaiting the user's live output.
  LIVE VERIFY ROUND 2 (2026-12-13 13:39): version confirmed 0.57.2 (same as sandbox), so the version-mismatch theory is dead. DECISIVE: Hyprland --verify-config run on the LIVE machine loads the plugin — its output showed the "[split-monitor-workspaces] Initializing" line, "Remapping all monitors", and "config ok". So the fix is proven correct against the user's real binary + config + symlink. BUT the running session's log (/run/user/1000/hypr/<sig>/hyprland.log) has NO plugin lines: that log's signature timestamp 1796890020 = 2026-12-10 10:07, i.e. this Hyprland instance started 3 days BEFORE the fix (2026-12-13). It loaded the old config at startup (native variant, no plugin) and the user's hyprctl reload did not re-initialize the plugin (no Lua/plugin lines anywhere in the log). Conclusion: the session is stale — a full restart (relogin) is required; hyprctl reload is not enough here. The check was updated to drop the unreliable "(or hyprctl reload)" alternative. Awaiting user restart + log re-check.

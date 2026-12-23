# control-center: Display page opens with a small delay (four VCP reads)

Opening the Display page re-reads four values before the menu appears:
`display_page` runs `ddc-display.sh get` for VCP 10/12/87/62 (Brightness,
Contrast, Sharpness, Audio volume) on every render, and each call is one
`ddcutil getvcp` i2c read (`read_vcp` in ddc-display.sh). After task 071
(commit 8f8ea80, unverified/) the `ddcutil detect` stall is gone — the
display list is cached and the row is gated on `available --cached` — so
these four reads are the whole remaining open cost. ddc-display.sh caches
only the display list, never VCP values.

## Goal

The Display menu appears immediately: the four values answer from a local
cache (or "?" on a cold cache) while a background refresh updates them, and
a successful set updates the cached value right away so the next render
never shows a stale number after an explicit change.

## Subtasks

- [x] Interview at pickup: cold-cache UX ("?" values plus background
      refresh — the task 071 "checking…" precedent) and the staleness rule
      for cached values. Resolved unattended per the 2026-12-16 notes.
- [x] Cache the last displayed values per monitor target; refresh them in
      the background per render; update the entry after a successful set.
- [ ] `make lint` + matching tests; `code-review`; commit; live check: the
      Display page opens instantly even with a cold value cache.

---
date: 2026-12-16
commit: `29a9be4`
files: `modules/control-center/home/.local/bin/dotfiles-control-center tests/control-center.sh`
check: 1. ./install.sh, then open the control center → Configuration → Display: the menu appears immediately (no seconds-long stall).
    2. Cold value cache (first open, or after rm -rf ~/.local/state/dotfiles/ddc-values): the four rows read '? %' and the real values appear once the background probe lands (reopen the page or act once).
    3. Set Brightness (or Contrast/Sharpness/Audio volume) on the page: the row shows the new value on the next render — never the old number after an explicit change.
    4. Monitor submenu: pick a single monitor — the rows answer from that monitor's own cache; switch back to All monitors and the previous values are there.
notes: Split from task 071 at the user's request (2026-12-13, right after
       071 went unverified): 071's live check stays focused on the
       Configuration and Update pages. Design constraints to weigh at
       pickup: the cache can live in the control center (STATE_DIR) or in
       ddc-display.sh next to the existing runtime display cache; the
       Monitor submenu already answers from the cached display list and is
       not part of the delay; do not change plain `ddc-display.sh get`
       semantics — panel-brightness.sh relies on fresh values on keypress.
  2026-12-16 (autonomous run): interview subtask cannot run unattended; the Goal text already prescribes the UX, so the design is decided from it. Decisions: (1) cold cache renders the four rows as '?' (the existing ${current:-?} fallback) and one background probe fills the cache; (2) staleness rule — no TTL: every page render spawns one background probe (skipped while a probe of this process is still in flight), so out-of-band changes (monitor OSD, panel-brightness keys on desktops) reach the cache within one render cycle; a successful set rewrites its cache entry immediately so the next render never shows a stale number after an explicit change; (3) a probe re-checks the cache file mtime before writing and skips when it changed mid-probe — a set that landed during the probe wins over stale values; (4) cache lives in the control center's STATE_DIR ($STATE_DIR/ddc-values/<target>, target 'all' or the display number), read at call time like idle.conf so tests can point it at a temp dir; ddc-display.sh stays untouched — plain 'get' keeps fresh-value semantics for panel-brightness.sh (hard constraint from the split note). (5) per-monitor-target cache: switching the Monitor target re-reads that target's file; the Monitor submenu keeps using the cached display list (071).
  2026-12-16: implemented. dotfiles-control-center: display_page now renders the four percentage rows from a per-target cache ($STATE_DIR/ddc-values/<all|N>, '<vcp> <percent>' lines) — display_cache_file/get/store helpers; display_refresh_bg spawns one background probe per render (four ddc-display.sh get, skipped while a probe of this process is in flight) that re-checks the cache mtime (stat -c %.Y) before writing so a set landing mid-probe wins; a successful set stores its value right away. ddc-display.sh untouched (hard constraint). tests/control-center.sh: 7 new checks (cold open with hanging reads, warm open, probe fill, set-stores-and-probe-skips, per-target cache, probe --display unit, cache helper round-trip). 101/101 green x3; make lint ok; tests/ddc-display.sh 9/9; tests/panel-brightness.sh 13/13; make check: lint/test/doctor ok, audit fails only on two pre-existing issues (see below). Mutation evidence (red->green, file restored each time): (A) render reverted to synchronous ddc-display.sh get -> 5 FAIL (cold open, warm open, fill, set, target); (B) set-path display_cache_store call removed -> 'display set' FAIL; (C) mtime guard disabled -> 'display set' FAIL (stale probe clobbers 42); (D) in-flight guard disabled -> 'display set' FAIL (8 gets instead of 4). Fixed during testing: (1) my own guard first used stat -c %Y — second granularity missed a set in the same second as probe start, exactly the race it exists for; now %.Y. (2) test-infra bug found and fixed: the task-121 monitor-layout test leaves a setsid stub (rm -rf "\$(dirname \$4)") in \$stub, shadowing the real setsid for every later test in the file — my setsid-based tests ran the stub instead of the page; added rm -f \$stub/setsid after its last consumer. Observation: 'layout keep' failed once during mutation run B, green in all three clean runs — pre-existing timing sensitivity, not from this change. Pre-existing audit failures, out of scope, NOT from this diff: duplicate task id 133 (two files in unverified/) breaks scripts/check-task-files.sh; scripts/audit.sh:128 comment carries a hardcoded /home/<user> path (from commit 6df0c0c). Both predate this task.
  2026-12-16: code-review (Standards + Spec agents) done — no hard Standards violations. Spec found one real bug, fixed: a probe whose reads failed wiped the warm cache (all-fail rewrote the file empty; partial-fail dropped those lines). The probe now merges through display_cache_store — a code it could not read keeps its cached line (test 'a probe that cannot read a code keeps its cached line'; mutation E: probe write reverted to the old truncate-skip-empty -> that test FAIL ('10 75' dropped), green after restore). Spec (a.1): the set test now also asserts the post-set render row ('Brightness: 42 %'), tying the check to the Goal sentence. Standards suggestion taken: the setsid-stub rm moved after the layout-cancel test so that test stays hermetic (a stray setsid call hits the inert rm stub, not a real detached watchdog). Decided against changing, recorded: (i) residual race — the mtime guard checks then writes non-atomically; a set landing in that microsecond window is clobbered until the next probe heals it (inherent to the agreed guard design, self-healing within one render cycle); (ii) DDC_VALUES_BG stays declared mid-file next to its consumer (house style: ROFI_LOADING_PID too) — the top-of-file header describes task 071's per-process probes, this one is per-render, different semantics, not merged into that comment; (iii) the get_count==4 assertion is timing-sensitive by design (load-bearing for mutation D), the file's known flakiness class; (iv) per-process (not per-target) in-flight guard — permitted by notes decision (2), a target switch waits at most one probe for its refresh.

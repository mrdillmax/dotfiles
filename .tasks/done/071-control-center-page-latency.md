# control-center: Configuration and Update pages open with a small delay

Opening Configuration and Update in the control center still shows a small
delay before the rofi menu appears (user report 2026-12-08, after task 001
removed the 2 s bluetoothctl wait). Both pages do blocking work before they
build the menu:

- Configuration (`configuration_page`): `ddc-display.sh available` runs
  `ddcutil detect`, which takes 1-2 s on the first call (then cached in
  `$XDG_RUNTIME_DIR/dotfiles-ddc-displays`); recorded as residual risk in
  task 001.
- Update (`update_page`): `dotfiles-update-check.sh` makes a synchronous
  GitHub API call (curl `--max-time 10`, up to two requests: commits +
  compare) whenever the 6 h cache is missing, stale, or the local HEAD
  changed; the menu waits for it.

## Goal

The Configuration and Update menus appear immediately: every pre-menu probe
either answers from cache instantly or is refreshed in the background (row
appears or updates after the menu is up, or a notification on completion).

## Subtasks

- [x] Interview at pickup: acceptable UX for a cold/stale cache (show
      "checking…" and update after, hide the row until known, etc.).
      Resolved unattended per the 2026-12-13 notes: hide/wait-for-cache
      semantics + notification on completion.
- [x] Move `ddcutil detect` (Configuration) off the open path.
- [x] Move the update check (Update) off the open path.
- [ ] `make lint` + matching tests; `code-review`; commit; live check: both
      pages open instantly even with a cold cache.

---
date: 2026-12-13
commit: `8f8ea80`
files: `modules/control-center/home/.local/bin/dotfiles-control-center modules/control-center/home/.local/bin/dotfiles-update-check.sh modules/hypr/home/.local/bin/ddc-display.sh tests/control-center.sh tests/ddc-display.sh tests/update-check.sh`
check: 1. ./install.sh, then open the control center: Configuration and Update menus appear immediately (no 1-2 s stall).
  2. In a fresh session (cold DDC cache): the first Configuration open may lack the Display row, and a notification 'External displays ready…' arrives within ~2 s; reopen Configuration and the Display row appears instantly.
  3. Update page: the 'dotfiles: …' row appears instantly; with a cold or stale cache the row reads 'dotfiles: checking…' and a notification with the result arrives shortly after. Clicking the row still refreshes it on demand.
done: Configuration and Update open instantly: the pre-menu probes answer from cache and cold/stale caches refresh in the background with a completion notification; live-verified by the user on 2026-12-13.
notes: Split from the task-001 follow-up (2026-12-08): the user confirms a
       small delay remains on both pages. Kept as a separate task rather
       than folded into 058 (repo-optimization-inventory): 058 is a
       scope-confirmation planning task that implements nothing, while this
       is a concrete fix with known suspects in one module. Related: task
       001 (unverified/) removed the 2 s bluetoothctl wait; this covers the
       residual latency on the same pages.
  2026-12-10: user re-confirmed after task 001 went live-verified — Configuration and Update still do not open instantly; the user tolerates the delay for now ('поки терпімо'), task stays as the concrete fix. Task 001 is now done/ (hang fixed, live-verified); the residual latency documented here is exactly the reworked part the user meant.
  2026-12-13 (autonomous run): interview subtask cannot run unattended; decided the UX from the Goal text instead. Design: (1) dotfiles-update-check.sh gains --cached (answers from a valid cache only, no network; silent miss, exit 1); the unpushed/404 verdict now saves the cache too, otherwise the Update row would stay on 'checking…' forever on this repo (HEAD is 1 commit ahead of origin). (2) update_page: cached status instantly, else row 'dotfiles: checking…' + one background check per process that notifies 'dotfiles: <result>' on completion; clicking the row still does --refresh. (3) ddc-display.sh available gains --cached (session cache only; falls back to real detection when the runtime cache is unusable, so no-cache systems keep today's behaviour). (4) configuration_page: Display row only on a cached yes; on a cold cache the row stays hidden and one background 'available' per process notifies 'External displays ready — the Configuration page lists them' when detection finds monitors. Negative detection results stay uncached (hotplug must keep working).
  2026-12-13: implemented. dotfiles-update-check.sh: --cached flag (valid-cache-only, silent miss exit 1, --refresh wins over it) + unpushed/404 verdict now saves the cache. dotfiles-control-center: globals UPDATE_CHECK_BG/DDC_WARM guard one background probe per process; update_page shows the cached status or 'dotfiles: checking…' + background full check that notifies 'dotfiles: <result>'; configuration_page shows the Display row only on 'available --cached' success, else hides it and spawns one background 'available' that notifies 'External displays ready — the Configuration page lists them'. ddc-display.sh: available [--cached] (session-cache-only; falls back to real detection when DISPLAY_CACHE is unusable). bash -n + shellcheck clean on all three. Tests next: update-check.sh, ddc-display.sh, control-center.sh.
  2026-12-13: code-review (Standards + Spec agents) done — no hard violations, no scope creep. Fixes applied: ddc-display.sh usage line and the configuration_page comment overstated the unusable-cache fallback ('never detects'/'never waits') — reworded; both warm tests now sleep 0.5 s before their negative assertions so a wrongly spawned background probe is caught (Spec-agent nit). Mutation-check evidence: (1) ddc CACHED_ONLY guard neutered -> tests/ddc-display.sh red ('available --cached ran detection on a cold cache'), green after restore; (2) update-check miss-exit guard neutered -> tests/update-check.sh 4 FAIL, green after restore; (3)+(4) '--cached' dropped from both control-center call sites -> tests/control-center.sh 4 FAIL, green after restore (52/52). Edge flagged by both reviewers, kept as intended: --cached without a resolvable repo prints 'cannot check (offline)' and exits 0 before the cached-only guard (give_up runs first); update_page shows it as the status, no background probe. The cache cannot be validated without HEAD, the answer is deterministic and network-free, and an installed script resolves the repo through its symlink, so the edge only hits a detached copy. Kept as-is (house style): the repeated inline test-block shape and the two similar background-guard hunks — they wrap different commands and messages.

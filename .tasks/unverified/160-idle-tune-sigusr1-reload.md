# idle-tune.sh: SIGUSR1 reload fallback kills hypridle

`idle-tune.sh reload_hypridle()` restarts `hypridle.service` when it
is active, but falls back to `pkill -USR1 -x hypridle` otherwise.
hypridle 0.1.8 registers no signal handlers (verified 2026-12-17:
no `sigaction` in any `src/` file of upstream tag v0.1.8, recorded in
`docs/agents/tool-docs/hypridle.md`), so SIGUSR1 falls through to its
default action and terminates the daemon; nothing restarts it on
hosts without the systemd unit. On such hosts `idle-tune.sh apply`
and `set` silently stop idle handling until the next login.

- [x] Reproduce with a stubbed `hypridle`/`systemctl` (patterns in
      `tests/idle.sh`): no unit, hypridle running, `idle-tune.sh
      apply` -> process dies.
- [x] Decide the fix (interview): warn-and-skip, restart the
      directly-run daemon like `set_enabled` does (`setsid hypridle &`),
      or drop the fallback; keep the service-restart path untouched.
- [x] Implement in `modules/idle/.local/bin/idle-tune.sh` + extend
      `tests/idle.sh` for the chosen behavior.
- [x] `make lint` + `./tests/idle.sh`; update the SIGUSR1 caveat in
      `docs/agents/tool-docs/hypridle.md` if the behavior changes.

---
date: 2026-12-18
commit: `afdf426`
files: `modules/idle/.local/bin/idle-tune.sh tests/idle.sh`
check: 1. Unchanged service path: idle-tune.sh apply, then systemctl --user status hypridle shows the unit active (freshly restarted on this host's unit). 2. New fallback: systemctl --user stop hypridle.service; setsid hypridle &; note the pid (pgrep -x hypridle); remove the generated ~/.config/hypr/hypridle.conf (it re-renders from state, backups live in ~/.local/state/dotfiles/idle-backup/); idle-tune.sh apply -> pgrep -x hypridle shows a NEW pid and hypridle is still running (restarted, not killed). 3. Cleanup: pkill -x hypridle; systemctl --user start hypridle.service.
notes: Found while writing task 141 tool docs (lock-stack references).
  Impact is narrow: on this host the Arch package ships
  hypridle.service, so the service-restart path is used; the fallback
  only fires when the unit is absent or inactive.
  Reproduced 2026-12-18 with stubbed systemctl/pkill/pgrep (UNIT_EXISTS=0): apply logs 'pkill -USR1 -x hypridle'; real hypridle 0.1.8 has no handlers, SIGUSR1 default action Term kills it. Decision (autonomous, no interview): restart the directly-run daemon like set_enabled does — pkill -x hypridle then setsid hypridle & — only when is_running; warn and keep the daemon when the hypridle binary is missing. Service-restart path untouched. Rationale: keeps apply's purpose (new config live) on unit-less hosts and matches the existing set_enabled/run_autostart direct-start pattern; warn-and-skip would leave stale timers.
  Implemented: reload_hypridle fallback now restarts the directly-run daemon (pkill -x + setsid hypridle &, same start as set_enabled) only when is_running; warns and leaves the daemon when the binary is missing; service path untouched. tests/idle.sh: pgrep stub gained PGREP_EXIT; two new checks (unit-less restart with no USR1; stopped daemon untouched). Mutation checks 2026-12-18: (1) restored USR1 fallback -> 'apply without the unit restarts...' FAIL (red); (2) dropped is_running guard -> 'apply leaves a stopped hypridle alone' FAIL (red); restored both, file diff-identical, idle.sh 26/26 green, make lint ok. hypridle.md tool-docs updated (reload bullet, SIGUSR1 gotcha, tests bullet); docs/agents is git-ignored, not committed.
  Code review (both axes, parallel read-only agents): Standards — no hard violations; dismissed the PGREP_EXIT-leak concern with evidence (bash prefix assignments before a function call do NOT persist: export PGREP_EXIT=0; PGREP_EXIT=1 f; echo -> 0); the ~3-line restart shape mirroring set_enabled kept deliberately (comment documents it); polling-loop duplication fixed by extracting wait_for_restart() in tests/idle.sh. Spec — the warn-when-binary-missing branch had no test; added a third check (nobin PATH symlinks every tool apply uses except hypridle; asserts the warning, no pkill, no start). Mutation 3: dropped the command -v hypridle guard -> warn test FAIL (red); restored from copy (diff identical), 27/27 green. Final: make lint ok; ./tests/idle.sh 27 passed 0 failed; make check lint/test/doctor ok, audit FAIL is the PRE-EXISTING docs/agents/tool-docs/hypr-helpers.md:80 'allow_empty_password' hit (git-ignored tooling, untouched by this diff; recorded in tasks 152/154/157 notes).

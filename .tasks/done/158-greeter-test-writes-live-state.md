# tests/greeter.sh leaks a state log into the live $HOME

`tests/greeter.sh` runs `modules/greeter/.local/bin/greeter.sh` directly
(the first two greeter.sh invocations) without pinning `HOME` or
`XDG_STATE_HOME`. `greeter.sh` appends to
`${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/greeter.log`, so the test
writes into the live `$HOME` on every suite run. Observed on 2026-12-17:
the file gained entries during a baseline `./tests/run.sh` before any repo
change (first entry 02:13:01, pre-change run).

Fix: pin `XDG_STATE_HOME` (and `HOME`) to the temp tree for every
`"$SCRIPT"` invocation in the test, the way the later autostart section
already does (`env HOME="$autostart_home" XDG_STATE_HOME=...`). Keep the
hyprlock/notify-send stubs as they are.

Verification: `./tests/greeter.sh` stays green, and no new greeter.log
entry appears under the live `$HOME` while it runs (record the live log's
last line before and after; the test must not extend it).

---
date: 2026-12-18
commit: `7eaab7c`
files: `tests/greeter.sh`
check: 1. Record the last line of ${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/greeter.log (note if the file is absent).
  2. Run ./tests/greeter.sh: expect 6 passed, 0 failed.
  3. Re-read the log: last line unchanged, no new entries appeared.
done: Verified live 2026-12-18: greeter test green, no new live greeter.log entries; run.sh now pins HOME suite-wide as a backstop (1ee022f).
notes: Fixed 2026-12-17 under a direct user request (no task workflow): tests/greeter.sh now exports XDG_STATE_HOME="$work/state" at the top, which covers both "$SCRIPT" invocations and the lua include. Second live-state symptom the body did not cover: the lua check reads a live greeter.conf -- with the host ENABLED=0 (a control-center toggle) the include returns early and "STARTS 0" failed the test; the export isolates it too. Verification: ./tests/greeter.sh is 6/6 green on the host (live XDG_STATE_HOME exported, greeter.conf ENABLED=0 present); live greeter.log stayed at 70 lines across greeter.sh, control-center.sh and fish-autologin.sh runs after the fix (pre-fix baseline runs today added the 14:14:20 and 14:21:54 entries). The body's "(and HOME)" pin is optional: greeter.sh resolves the log via ${XDG_STATE_HOME:-$HOME/...}, so the XDG pin alone covers it.
  2026-12-18 ai-box session: the fix was already committed as 7eaab7c (ancestor of HEAD) with a clean working tree, so there is no new diff; review agents skipped per the empty-diff rule and the change was verified manually instead: the tests/greeter.sh hunk is exactly the XDG_STATE_HOME pin plus a comment (hyprlock/notify-send stubs untouched), and modules/greeter/.local/bin/greeter.sh:9 resolves the log via ${XDG_STATE_HOME:-$HOME/.local/state}, confirming the XDG pin alone covers the body's "(and HOME)". Sandbox verification: ./tests/greeter.sh is 6/6 green; the live $XDG_STATE_HOME/dotfiles/greeter.log is absent before and after the run while the state dir is writable, so the post-run absence proves no leak; make lint ok.

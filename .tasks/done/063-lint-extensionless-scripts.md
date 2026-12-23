# Lint every bash script, not just *.sh

`make lint` and the pre-commit hook scan only `git ls-files '*.sh'`, so
tracked bash scripts without the `.sh` extension have never been
shellchecked — locally or in CI.

- [ ] `hooks/pre-commit` and the `Makefile` `lint` target: extend the
      file set to every tracked file whose FIRST line is a bash/sh/zsh/
      ksh/dash shebang (keep `*.sh` included; do not switch to
      `git grep -l`, which matches shebang-looking lines anywhere in a
      file — `migrations/README.md` code blocks and `carla.desktop`'s
      `#!/usr/bin/env xdg-open` are the false-positive cases)
- [ ] Keep the existing severities: hook runs `shellcheck -S error`,
      `make lint` runs default severity; only the file set changes
- [ ] Fix the findings the wider net surfaces (measured 2026-12-06,
      re-verify line numbers before fixing):
      - `modules/ram-cache/home/.local/bin/ramcache`: SC2318 line 51
        (`local bytes="$1" kib=1024 ...` — split into two `local`s)
      - `modules/control-center/home/.local/bin/dotfiles-control-center`:
        3 warnings around the `nmcli`/`bluetoothctl`/`grep -Fxq`
        pipelines (old lines ~1305, ~1397, ~1934)
      - `modules/theming/home/.local/bin/qt5-app`: clean
- [ ] Mutation check: introduce a shellcheck error into
      `dotfiles-control-center`, confirm `make lint` goes red, restore
- [ ] make lint + ./tests/run.sh; code-review; commit; move to unverified

---
date: 2026-12-12
commit: `15c16ec`
files: `Makefile hooks/pre-commit modules/control-center/home/.local/bin/dotfiles-control-center modules/ram-cache/home/.local/bin/ramcache`
check: 1. make lint green on the host. 2. Control-center: the Wi-Fi and Bluetooth pages still report the correct radio state (the hardware checks switched from pipes to process substitution). Note: ramcache status/warm still errors on GiB/MiB sizes — a pre-existing awk divisor bug recorded in todo/120, not a regression of this change.
done: make lint and the pre-commit hook now cover every tracked file whose first line is a shell shebang; the surfaced shellcheck findings are fixed; user verified live on the host.
notes: Retro finding 2026-12-06. Evidence it matters: the
       Configuration-page-does-not-open bug lived in
       dotfiles-control-center — a file shellcheck has never seen;
       ramcache's SC2318 sat unnoticed. CI (.github/workflows/ci.yml)
       runs `make lint`, so widening the Makefile target fixes CI too.
  Baseline 2026-12-12: make lint green pre-edit; full test suite baseline pending.
  Wider net adds exactly 3 files: ramcache, dotfiles-control-center, qt5-app (qt5-app clean); hooks/pre-commit already covered via its own shebang.
  Line drift confirmed: SC2337 now 1312/1402/2069 (task said ~1305/1397/1934); SC2016 at 1764.
  SC2016 (info) at 1764 in config_install_cmd's Display arm blocks default-severity lint but is not in the task list: run_terminal executes the string via bash -lc (line 281), so "$USER" must stay literal in the generated command -> silence with a reason comment, keep single quotes.
  bash local verified empirically: all args expand before any assignment takes effect (local a=1 b=$((a+1)) prints 1), so the task's 'split into two locals' cannot clear both SC2318 warnings without duplicating the gib expression; fix uses one local per dependent value (3 locals).
  SC2337 fixes are real pipefail/SIGPIPE bugs, not cosmetics: grep -q exits early on match, producer dies with 141, pipefail turns a successful match into failure (wifi_hardware_present/bluetooth_powered false negatives). Fix per shellcheck: grep < <(cmd).
  Hook shebang test plan: IFS= read -r from < <(git show :path) + [[ =~ ]] (bash \b verified working), avoiding the pipefail/SIGPIPE gotcha documented in tests/AGENTS.md.
  Baseline suite pre-edit: 52 files, 735 passed, 0 failed; make lint green pre-edit.
  SC1124 gotcha: a '# shellcheck disable=' line placed inside case branches is a parse error; directives must sit in front of the whole 'case' (verified: one before 'case' covers every branch). SC2016 disable for the Display arm now sits in front of config_install_cmd's case.
  New file set verified to be exactly old set + the 3 extensionless scripts (diff against old '*.sh' + hooks/pre-commit set).
  Hook verified in a scratch repo (/tmp/opencode/hooktest, since no test covers it): S1 extensionless bash script with a shellcheck error -> blocked; S2 extensionless clean bash script -> passed; S3 extensionless non-shell (xdg-open shebang .desktop, .txt) -> passed; S4 *.sh error regression -> blocked.
  Mutation check done: appended an unquoted echo to dotfiles-control-center, make lint went red (SC2086), restored byte-identical from backup, lint green again.
  Post-edit verification: make lint green; ./tests/run.sh 52 files, 735 passed, 0 failed (identical to baseline).
  Code review done. Spec: approve (no missing/partial requirements, no scope creep, nothing implemented wrong; independently re-verified lint green and 735/0). Standards: one fix applied — the migrations/README.md example cited in the task body is stale (removed in e13769e, 2026-12-10); no tracked non-.sh file has a mid-file shebang line today (the 24 mid-file '#!/bin/sh' lines are stubs inside tests/*.sh, already in the set via *.sh), so both comments now cite only verified cases (generic code-block rationale + carla.desktop xdg-open). SC2016 comment now states the directive covers the whole case (forced by SC1124). Accepted judgement calls: regex duplicated in Makefile/hook (hook is symlinked standalone; cross-reference comments added); word-splitting on spaces in the file list (pre-existing pattern, no such files).
  NEW BUG found while fixing SC2318, shipped as todo/120 instead of this diff: human_bytes' awk programs reference shell vars gib/mib without -v, so the GiB/MiB branches divide by zero (gawk fatal, rc=2). At HEAD every call failed (stale local -> gib=0 -> always GiB branch); after this task's local split only GiB/MiB still fail, KiB works. ramcache status/warm stay broken on big sizes until 120.
  Commit attempt 1 blocked by the repo hook (it works as designed): the Makefile comment 'modules/*/home/.local/bin/*' trips the machine-specific WARN — the lookbehind only excludes [A-Za-z0-9._/-] before '/home/', and '*' is not in that set. Rephrased the comment to "the modules' ~/.local/bin tools" (no literal /home/<seg>/ sequence); hook comment and code are unaffected.

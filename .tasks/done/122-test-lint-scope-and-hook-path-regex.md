# Test the lint scope and the hook home-path regex

Task 063 widened `make lint` and the pre-commit hook to every tracked file
whose FIRST line is a bash/sh/zsh/ksh/dash shebang, and CI runs `make lint`.
Both changes ship with manual verification only, and the hook's
machine-specific WARN regex false-positives on glob repo-relative paths,
blocking legitimate commits. Fix the regex, then add the two tests below so
a silent narrowing turns CI and the suite red.

## Hook regex fix

In `hooks/pre-commit`, `warn_re` flags `/home/<user>/` paths. Its lookbehind
excludes word characters, `.`, `_`, `/`, `-` before the match, so
repo-relative paths written with a glob (`modules/*/home/...`) or a
placeholder (`<name>/home/...`) trip the WARN and block non-interactive
commits. Replace the lookbehind `(?<![A-Za-z0-9._/-])` with:

    (?<![A-Za-z0-9._/*-])(?<![a-z]>)

`*` joins the first class; the second lookbehind keeps `<name>/home/`
passing because `e>` precedes `/home/`. Keep `<` and `>` out of the first
class: a bare `>` before `/home/` must stay flagged (adding it let
`>/home/<user>/x` through unflagged).

The rest of `warn_re` (the `/home/<seg>/` body and the UUID alternative)
stays. Verify with `grep -qIPe` — the test below asserts the same cases
(verified 2026-12-12 against the full pattern):

- no WARN: `modules/*/home/.local/bin/`, `<name>/home/.local/bin/`,
  `modules/hypr/home/x/`, `cp f modules/*/home/x/`
- WARN: `>/home/<user>/x`, `2>/home/<user>/x`, `</home/<user>/x`, `=/home/<user>/x`,
  `sync to /home/<user>/x/`, `cp f /home/<user>/x/`

## Tests (tests/AGENTS.md conventions)

- [x] `tests/lint-scope.sh`: build a temp git repo, copy the repo's
      `Makefile` in, add fixture files (untracked is fine; `.md` fixtures
      need a final newline — the md check runs too), run `make lint` there
      and assert: a shellcheck error in an extensionless first-line-shebang
      script turns lint red; a clean extensionless script stays green; a
      `*.sh` file is linted regardless of shebang; a shebang-looking line
      NOT on the first line of a non-.sh file stays green; a `.desktop`
      file whose first line is `#!/usr/bin/env xdg-open` stays green.
- [x] `tests/pre-commit.sh`: `git mv tests/pre-commit-newline.sh`
      (819f813) to `tests/pre-commit.sh`, keep its final-newline coverage,
      and extend it — its throwaway-repo scaffolding (hook +
      `lib/secrets.sh` copied in, `run_hook`/`expect_block`/`expect_ok`/
      `clean_case`) is the setup these scenarios need. Give every new
      fixture a final newline: the hook blocks staged text files without
      one, or the pass scenarios fail for the wrong reason. Stage the
      scenarios and assert block/pass:
      1. extensionless bash script with a shellcheck error -> blocked
      2. extensionless clean bash script -> passes
      3. non-shell staged files (`xdg-open` shebang `.desktop`, `.txt`) ->
         passes
      4. `*.sh` with a shellcheck error -> blocked (regression)
      5. staged content with `modules/*/home/` -> no machine-specific WARN;
         staged content with `>/home/<user>/x` -> WARN blocks in non-tty
- [x] Mutation check per guarded behavior, each confirmed by running the
      specific test file and grepping its FAIL line (root AGENTS.md,
      Testing): narrow the Makefile set back to `*.sh` -> lint-scope test
      red; revert the hook's shell-script detection to `*.sh` only ->
      pre-commit scenario 1 red; revert the warn lookbehind -> pre-commit
      scenario 5 red. Restore and confirm green each time.
- [x] make lint + ./tests/run.sh; code-review; commit; move to unverified

---
date: 2026-12-18
commit: `bafc6fe`
files: `hooks/pre-commit tests/lint-scope.sh tests/pre-commit.sh`
check: 1. ./tests/run.sh lint-scope pre-commit — both files green (the tests copy the real hooks/pre-commit and Makefile into throwaway repos, so they exercise the hook fix and the lint scope on the host); 2. make lint green.
done: User-confirmed closure 2026-12-18: no rendered $HOME changes, so no live install verification; the task checks re-run green in-session (./tests/run.sh lint-scope pre-commit: 17 passed; make lint ok). The one full-suite failure (tests/control-center.sh) is external: the uncommitted hosts/desktop/monitors.conf.sh edit sets MON_COUNT=2 while the test expects the shipped MON_COUNT=0.
notes: From the 063 retro, user-reviewed. 063's scope widening was verified
       only manually (mutation check + scratch-repo hook scenarios); a silent
       narrowing of the glob would re-create the 063 situation in CI without
       anything turning red. The shebang regex is duplicated in Makefile and
       hooks/pre-commit; review accepted the duplication, a shared lib/ helper
       was rejected (retro option c). The user's lookbehind supersedes the
       retro's first proposal (adding `<>` to the class let `>/home/<name>/file`
       through unflagged); the replacement above was verified case-by-case
       with grep -qIPe on 2026-12-12.
  User decision: reuse tests/pre-commit-newline.sh (819f813) — git mv it to tests/pre-commit.sh and extend it with the hook scenarios, instead of a second test file; no tracked file references the old name (grep, 2026-12-12). Its throwaway-repo scaffolding (hook + lib/secrets.sh copied in, run_hook/expect_block/expect_ok/clean_case) is the setup the scenarios need. The hook gained a final-newline block since 063 (819f813, hooks/pre-commit:73-85), so every new fixture must end with a newline or the pass scenarios fail for the wrong reason. warn_re (hooks/pre-commit:130) still carries the old lookbehind, so the regex-fix section stands as written.
  Baseline 2026-12-16: make lint ok; ./tests/run.sh green (69 files, 1027 passed, 0 failed) before any change. New lookbehind verified with grep -qIPe on all 10 task cases (4 no-WARN incl. glob and <name>/, 6 WARN incl. >/, 2>/, </, =/, spaced paths); old lookbehind WARNs on modules/*/home/ (the bug), confirmed the same day.
  Mutation checks 2026-12-16, each confirmed red by running the specific test file and grepping its FAIL line, then restored from a cp backup (diff clean) and green: (1) Makefile set narrowed to *.sh only -> tests/lint-scope.sh FAIL 'lints an extensionless script whose first line is a shell shebang (rc=0, out: lint: ok)', restore -> 5 passed; (2) hook shell detection reverted to *.sh only (shebang branch -> continue) -> tests/pre-commit.sh FAIL 'blocks an extensionless script with a first-line shell shebang' (11 passed, 1 failed), restore -> 12 passed; (3) warn lookbehind reverted to the exact original (?<![A-Za-z0-9._/-]) (line diffed against git HEAD) -> tests/pre-commit.sh FAIL 'passes staged content with a modules/*/home/ glob path' (11 passed, 1 failed), restore -> 12 passed. Gotcha hit during (3): an unanchored perl s|[0-9._/])|...| matched every '<class-char>)' in the hook (comment '...)', idx=$((idx + 1)), 2>&1) and corrupted 3 lines; caught by diffing against the backup, restored and re-applied the mutation with a \Q...\E exact match. Pre-existing unstaged change found: modules/apps/home/.config/dolphinrc gained a [Search] What=FileContents block (live dolphin rewrote the linked config); not part of this task, left dirty, must not be committed. Test design notes: tests/pre-commit.sh WARN scenarios run via run_hook_notty (setsid -w, hook rc/out to files) so the WARN prompt cannot wait for input on an interactive run; the shellcheck-block scenarios record a pass and skip when shellcheck is missing (suite convention); block fixtures use parse errors because the hook runs shellcheck -S error (SC2154-style warnings would not block), while lint-scope red fixtures use a shellcheck-only warning (SC2154) so bash -n passing proves shellcheck itself turned lint red.
  Checks 2026-12-16 after the fixes below: make lint ok; ./tests/run.sh green (70 files, 1038 passed, 0 failed); shellcheck -x clean on hooks/pre-commit + both new tests. Two findings while running make check: (1) tests/pre-commit.sh initially lacked the final newline -> tests/style.sh red; appended it, style 123 passed. (2) scripts/audit.sh's home-path grep (audit.sh:157, carries the SAME old lookbehind, excludes tests/ and *.md) flagged the new hook comment's literal >/home/<user>/x; reworded the comment to 'a redirect into the user's home directory' — audit home-path now PASS. Test fixtures with /home/<user>/x under tests/ are safe from audit (tests/ excluded) and from the hook's own WARN scan (tests/* skipped). Pre-existing, NOT caused by this task: audit's Monitor portability check FAILs on DP-1/HEADLESS-2 example literals in docs/agents/tool-docs/hyprland.md (untracked local agent docs, dated 2026-12-13/14; audit.sh last touched in 1f11895); recorded in personal/todo/156-audit-monitor-check-tool-docs.md. make check after the fixes: lint ok, test ok, doctor ok (sandbox-only WARNs), audit FAILED on that one pre-existing finding only.
  Code review 2026-12-16 (Standards + Spec subagents on the working-tree diff at 7080dd6), findings fixed before commit. Spec: no scope creep, nothing wrong; one partial — the <name>/home/ placeholder case had no test guard (dropping just (?<![a-z]>) while keeping * would have kept the suite green). Fixed: warn-glob fixture now carries three no-WARN lines (glob, placeholder, plain relative — all grep-verified), and a fourth mutation confirms the guard: removed only (?<![a-z]>) from warn_re -> tests/pre-commit.sh FAIL 'passes staged content with repo-relative glob, placeholder and plain paths' (11 passed, 1 failed), restored from backup (diff clean) -> 12 passed. Standards: (1) hard — tests/lint-scope.sh lacked the final newline (the write tool had trimmed it from both new test files; style.sh did not catch it while untracked); appended, style 123 passed. (2) comment — the Makefile newline check covers *.md only; lint-scope.sh comment scoped accordingly. (3) the pre-commit.sh header's 'shebang-looking lines elsewhere' claim had no scenario; notes.txt now carries '#!/bin/bash' as its second line. (4) question — literal /home/<user>/x in the fixture (real username, root AGENTS.md hard rule 3): replaced with synthetic /home/<name>/x; regex behavior identical, the spec's 10-case list was verified separately via grep -qIPe (see earlier note). Final after all review fixes: make lint ok; ./tests/run.sh green (70 files, 1038 passed, 0 failed).

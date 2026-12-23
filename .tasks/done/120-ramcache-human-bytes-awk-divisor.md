# ramcache human_bytes divides by zero in awk

`human_bytes` in `modules/ram-cache/home/.local/bin/ramcache` passes only
`b` into awk (`awk -v b="$bytes" 'BEGIN { printf "%.1f GiB", b / gib }'`),
but the awk program also references the shell variables `gib`/`mib`, which
awk never receives — uninitialized in awk, so the GiB and MiB branches die
with `awk: fatal: division by zero`. User-visible effect: `ramcache status`
and `ramcache warm` print awk errors instead of human-readable sizes.

Found while fixing SC2318 in task 063 (whose `local` split fixed branch
selection and the KiB branch only). Verified 2026-12-12: gawk 5.4.1 exits 2
on `awk -v b=5 'BEGIN { printf "%.1f", b / gib }'`; at HEAD every call took
the GiB branch (stale `local` made `gib` 0) and failed on all test values,
after the 063 split only the GiB/MiB branches fail (5 GiB errors, 2 KiB and
512 B format correctly).

- [x] Pass the divisors into awk (`-v g="$gib"` / `-v m="$mib"` or similar)
      so every branch computes
- [x] Add a stub-based test for `human_bytes` (the module has no tests/ file)
- [x] make lint + ./tests/run.sh; mutation check; code-review; commit;
      move to unverified

---
date: 2026-12-20
commit: `dd17200`
files: `modules/ram-cache/home/.local/bin/ramcache tests/ramcache.sh`
check: 1. After ./install.sh, run 'ramcache status': the RAM and warm-limit lines must show human-readable sizes (e.g. '62.7 GiB total') with no awk errors. 2. 'ramcache warm <small-dir>' prints 'warming <size> from <dir>' with a GiB/MiB/KiB size and no awk errors.
done: User confirmed live 2026-12-20: ramcache status and warm print human-readable sizes with no awk errors after ./install.sh.
notes: Pre-existing bug, not a shellcheck finding (shellcheck cannot see
       that awk never receives gib/mib); kept out of 063 per the task
       workflow rule that discovered fixes ship as their own task.

       2026-12-16 baseline: reproduced — gawk 5.4.1
       `awk -v b=5368709120 'BEGIN { printf "%.1f GiB", b / gib }'`
       prints "division by zero", rc=2. grep: the gib/mib-in-awk pattern
       exists only in ramcache (no other file to fix).
       Decision: test seam = source the script and call human_bytes, the
       repo pattern (tests/battery.sh sources battery-alert.sh, whose
       dispatch is guarded by `[[ ${BASH_SOURCE[0]} == "$0" ]]`; same
       guard in powermenu.sh, mouse-tune.sh, dotfiles-control-center).
       ramcache has no such guard yet, so add it — that is the
       test-enabling change, not the fix. human_bytes needs no stubs
       beyond the temp HOME/XDG tree: its only external tool is awk,
       which must be the real one to test the division.
       Plan: guard + test -> red on GiB/MiB branches -> fix awk divisors
       (`-v d=`) -> green -> mutation check (revert to the buggy form,
       expect red, restore, expect green).

       2026-12-16 results: red confirmed first (5 FAIL GiB/MiB, 2 PASS
       KiB — exactly as the task predicted). Fix: `-v d="$gib"` /
       `-v d="$mib"` passed into both awk programs. Green: 7/7.
       Mutation check: reverted both lines to the buggy form (diff
       verified), `bash tests/ramcache.sh | grep FAIL` -> 5 FAIL lines,
       restored from /tmp/opencode/ramcache.good (diff clean, trailing
       newline kept), 7/7 green again.
       make lint: ok. ./tests/run.sh: 69 files, 1017 passed, 0 failed.
       CLI after the guard: `ramcache --help` and `ramcache status`
       work; status prints real sizes (62.7 GiB total on this host)
       where before the fix the GiB/MiB fields printed empty with awk
       errors.
  Code review (Standards + Spec subagents, diff vs HEAD 2be014e): no hard violations, no missing/partial requirements, no scope creep. Judgement calls: kept the two awk lines as-is (a helper would need a third -v for the unit; two lines stay simpler); removed the dead $work/config/dotfiles mkdir from the test. The guard is locked in implicitly: without it, sourcing ramcache in the test runs the dispatcher (rc=2) and fails the file. Task wording 'stub-based' accepted as a deliberate deviation recorded above.

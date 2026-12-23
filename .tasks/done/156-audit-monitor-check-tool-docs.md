# Audit: exclude local agent docs from the monitor-portability check

`make audit` fails on two lines of `docs/agents/tool-docs/hyprland.md`
(git-ignored local agent tooling, not shipped): the Monitor portability grep
in `scripts/audit.sh` flags the `DP-1` and `HEADLESS-2` example literals in
its dispatcher tables. The check's pass message already says "no hardcoded
monitor names outside the host preset and docs", but the exclusion list only
covers README.md. Found 2026-12-16 while running task 122's `make check`;
pre-existing (tool-docs dated 2026-12-13/14, audit.sh untouched since 1f11895).

Decide how the check should ignore local agent docs — exclude `docs/agents/`
(or all of `docs/`) from the grep, or rewrite the doc lines — then verify:

- [ ] `./scripts/audit.sh` passes the Monitor portability section and no
      other section regresses.

---
date: 2026-12-18
commit: `6df0c0c`
files: `scripts/audit.sh tests/audit-monitors.sh`
done: Superseded by 163 (same fix, 6df0c0c, user-verified green); closed as duplicate.
notes: Superseded by 163 (commit 6df0c0c, in unverified/): same finding, same fix (top-level docs/ excluded by full-path post-filter, pinned by tests/audit-monitors.sh); make audit green (16 passed, 0 failures). Close as duplicate once 163 is user-verified.

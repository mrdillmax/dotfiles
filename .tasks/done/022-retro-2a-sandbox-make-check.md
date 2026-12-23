# Retro #2a: sandbox-friendly make check

---
date: 2026-12-07
commit: `218aae4`
files: `AGENTS.md Makefile scripts/audit.sh`
check: nothing to install (repo dev scripts only). On the live machine
  run `make check`: all four targets must run and print the summary;
  audit's monitor-name check must PASS (comment filter) and unit
  verify must pass (battery-alert + swayosd now installed). Sandbox
  side already verified by the agent: `AI_BOX=1 make check` exits 0.
done: Verified live: make check runs all four targets and prints summary, lint/test green, audit monitor-name check PASSes. Unit verify still FAILs on stale battery-alert.service and doctor on missing brightnessctl — separate live-state issues, split into task 068.
notes: AI_BOX=1 is the sandbox marker; only scripts/audit.sh reads
  it. Outside the sandbox only the monitor comment filter
  changed. The swayosd package the user installed removes the
  other former live FAIL.

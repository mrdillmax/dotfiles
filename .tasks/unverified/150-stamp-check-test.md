# Tool docs: stamp-check test

Add `tests/tool-docs.sh`: a cheap guard that every file in
`docs/agents/tool-docs/` carries verification stamps — drift protection
required by task 085 ("optional mechanical check").

- [x] Read `tests/AGENTS.md` first; follow test conventions and stub
      rules there.
- [x] Check: every `*.md` in `docs/agents/tool-docs/` (INDEX.md and
      INVENTORY.md exempt) contains at least one stamp — a bracketed
      group with a spaced pipe or a verification date (the real files
      deviate from the `[version | date | source]` order INDEX.md
      describes; see `notes:`); every per-tool file is listed in
      INDEX.md. Skips green when the directory is absent (fresh clone
      — `.gitignore:56` ignores `/docs/agents/`).
- [x] Register in `tests/run.sh`: it globs `tests/*.sh`, no edit
      needed; chmod 755 done.
- [x] Mutation check per AGENTS.md (stamp-less micro.md → FAIL,
      restored byte-identical → green; recorded in `notes:`).
- [x] Run `make lint` (ok) and `./tests/run.sh` (76 files, 1161
      passed, 0 failed).

---
date: 2026-12-18
commit: `55c2b65`
files: `tests/tool-docs.sh`
check: ./tests/run.sh tool-docs prints '3 passed, 0 failed' on a host that has docs/agents/tool-docs/ (the guard then checks every per-tool file there; on a fresh clone it skips green instead).
notes: Depends on: several tool-docs files existing (run after the first 2-3 follow-ups). Created 2026-12-13 from 085 split.
  Design (probed against the live dir, 2026-12-18): stamp rule = at least one bracketed group (multiline allowed, perl -0777) containing a spaced pipe ' | ' or a date 20YY-MM-DD; the literal format note '[version | date | source]' is stripped first (it would count as a stamp). Real files deviate from INDEX.md's stated order: stamps are '[source | version | date]', 2-field ('[help | 2.1.2-1]'), pipe-less ('[man fish(1)]'), some multiline (titlebar-stack.md) — the union rule is green for all 34 per-tool files. INDEX.md + INVENTORY.md excluded from the stamp check (INVENTORY has 0 stamps, uses a 'Verified' header). Listing check: every per-tool file appears in INDEX.md as backtick-quoted name — all 34 listed today. docs/agents/ is git-ignored (.gitignore:56) → fresh clone skips green. run.sh globs tests/*.sh automatically: no registration edit needed, only chmod 755.
  Implemented tests/tool-docs.sh: check_dir() over fixture dirs (unlisted file, stamp-less file, clean dir) + real docs/agents/tool-docs/ guard, skip green when the dir is absent. Mutation check 2026-12-18: replaced micro.md with a stamp-less doc (cp backup first — the dir is git-ignored, git cannot restore it) → FAIL 'micro.md: no verification stamp' rc=1; restored byte-identical (cmp) → 3 passed rc=0. A weaker mutation (grep -v '|' on the file) stayed green: orphaned multiline-stamp fragments still matched the date rule — the fixture set, not the checker, is the regression net for that. make lint ok; ./tests/run.sh 76 files, 1161 passed, 0 failed.

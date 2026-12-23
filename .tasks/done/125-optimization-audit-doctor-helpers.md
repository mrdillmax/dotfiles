# Optimization: unify the audit/doctor diagnostic helper duplication

Cluster A of the 058 dedup split (personal/repo-optimization-inventory.md
§C). scripts/audit.sh:27-33 and scripts/doctor.sh:71-114 both source
lib/common.sh and then shadow warn/ok/section/note/has with counting
versions (doctor adds a JSON mode); the color setup is duplicated too.
json_escape exists in scripts/doctor.sh and scripts/dns-check.sh.

- [x] Test baseline first (058 scope rule): confirm a test covering the
      output and exit-code behavior of audit.sh and doctor.sh exists and
      is green BEFORE the refactor — tests/doctor-managed.sh and
      tests/audit-units.sh touch them; where coverage is too thin, add a
      stub-based test first (tests/AGENTS.md conventions)
- [x] Unify the duplicated helpers — parameterized counting/JSON-capable
      helpers in lib/common.sh or a prelude only the diagnostic scripts
      source; user-visible output format and exit codes must not change
- [x] Keep a copy only where merging would break the repo structure or
      add indirection for no gain — say why in the commit message and
      task notes (058 keep-rule)
- [x] Tests green after the refactor; make lint; code-review; commit;
      move to unverified

Notes: split from 058 on 2026-12-12 after the user confirmed the scope
(behavior-neutral cleanliness, structural dedup approved). Independent of
126-130; no known affected tasks. Run anywhere in the optimization
series; both scripts are repo-side (they can source lib/), so this is
the easiest cluster and a good first dedup slice.

---
date: 2026-12-18
commit: `ab911c2`
files: `lib/common.sh lib/diag.sh scripts/audit.sh scripts/doctor.sh scripts/dns-check.sh tests/diag-output.sh`
check: 1. ./tests/run.sh diag-output doctor-managed audit-units module-package-gate dns — green (29+43 assertions). 2. ./scripts/audit.sh, ./scripts/doctor.sh and ./scripts/dns-check.sh run with the same output format and exit codes as before; ./scripts/doctor.sh --json | jq . is valid. 3. audit's single FAIL ('hardcoded monitor names', git-ignored docs/agents/tool-docs) is pre-existing and unrelated — task 133 owns the fix.
done: Unified the audit/doctor/dns-check diagnostic helpers into lib/diag.sh (user-visible output and exit codes unchanged); tests/diag-output.sh pins the output/exit-code contract (29 assertions, mutation-checked); full suite 1067/0, make lint ok; the single audit FAIL is pre-existing (task 133). Retro follow-up without a task file (user request): make lint now checks the final newline on every text file (39debfe); SC2319 gotcha added to tests/AGENTS.md (git-ignored).
notes: Design (autonomous, approved scope): new prelude lib/diag.sh sourced by audit.sh/doctor.sh/dns-check.sh after lib/common.sh; it owns has/section/note/json_escape/csv_escape, the level->color map, the counting printf (diag_record with a WIDTH parameter and DIAG_ARRAYS/DIAG_JSON/DIAG_GUM gates) and DIAG_SECTION. C_BOLD joins lib/common.sh's color block (audit/doctor duplicated that whole block just to get C_BOLD). Level printers stay as thin per-script wrappers (audit pass/warn/fail, doctor record/ok/warn/fail/skip) because call sites use them by name; dns-check keeps its own %-5s printer and lowercase counters (its loop builds json_rows inline) and adopts only json_escape - converting it would restructure working code for no dedup gain (058 keep-rule). json_escape unifies on doctor's superset (handles newline/tab/CR too); dns messages contain none of those, so its JSON output cannot change. doctor keeps JSON/GUM as its own variables and syncs DIAG_JSON/DIAG_GUM; record() becomes a diag_record wrapper with WIDTH=7.
  Baseline (2026-12-16, pre-refactor): tests/doctor-managed.sh, tests/audit-units.sh, tests/module-package-gate.sh, tests/dns.sh green (43 passed). Coverage of the output/exit-code contract was thin (no padding/summary/exit assertions), so tests/diag-output.sh was added first: 29/29 green against the unrefactored scripts; it pins doctor text+JSON, audit text, dns-check text+JSON (schema, summaries, per-level line counts vs summary, rc==FAIL>0, rc==JSON .exit, exact level padding: doctor %-7s, audit none, dns-check %-5s) plus stub-forced DNS FAIL paths (doctor rc=1, dns-check rc=1 + emergency help) and a deterministic healthy dns-check run (rc=0). Mutation check per tests/AGENTS.md: doctor.sh %-7s->%-6s -> 2 padding assertions red (27/2), restored -> 29/0; audit.sh pass() counter removed -> summary assertion red (28/1), restored -> 29/0; both scripts diff-clean against HEAD after restore. Pre-existing finding (not this task): scripts/audit.sh 'Monitor portability' FAILs in this tree because the grep does not exclude docs/ while its pass message says 'outside the host preset and docs' (hits git-ignored docs/agents/tool-docs/hyprland.md lines); actionable, split to a separate todo task.
  Implemented (2026-12-16): lib/diag.sh (has/section/note/diag_record/json_escape/csv_escape + DIAG_JSON/DIAG_GUM/DIAG_ARRAYS/DIAG_SECTION gates); C_BOLD moved into lib/common.sh's color block (SC2034 disable with reason, AUR_GPG_FLAGS pattern); audit.sh keeps pass/warn/fail as diag_record wrappers (unpadded), doctor.sh keeps record()->diag_record(...7) + ok/warn/fail/skip and syncs DIAG_JSON/DIAG_GUM/DIAG_ARRAYS=1, dns-check.sh drops its json_escape copy only (its %-5s printer, lowercase counters and inline json_rows loop stay - see design note above). Verification: tests/diag-output.sh 29/29 with summaries byte-identical to the baseline (doctor 23 OK/12 WARN/2 FAIL/11 SKIPPED, audit 12 passed/4 warnings/1 failures); full suite ./tests/run.sh 71 files 1067 passed 0 failed; make lint ok; make check: lint ok, test ok, doctor ok (0 FAIL), audit FAILED - the single FAIL is the pre-existing 'hardcoded monitor names' hit in git-ignored docs/agents/tool-docs/hyprland.md (reproduced before the refactor; unrelated to this diff; todo task to be added).
  Code-review (both axes, uncommitted diff vs HEAD): Standards 0 hard violations; fixed comment inaccuracies it found: doctor.sh gate comment overclaimed note suppression under gum (note prints under GUM by design - old doctor gated note on JSON only), lib/diag.sh header said the same, test header claimed 'never fixed counts' while pinning the XDG_STATE_HOME-deterministic SKIPPED line and did not mention the no-invocation-logging stub deviation (now stated). Nameref contract (level == counter variable name): verified under set -u a level without a counter fails loudly ('unbound variable', rc!=0), so no guard added (3 fixed call sites; a guard would be speculative) - documented in diag_record's comment. Spec: no missing requirements, no scope creep, no wrong implementations; dns_collect messages carry no control characters (tr '\n' ' ' + single-line dig answers), so dns-check's json_escape superset cannot change its JSON. Review questions answered: (Q1) dns-check sourcing the whole diag.sh for json_escape is deliberate - one prelude for the three diagnostic scripts is the approved design, a single-function file would fragment it; (Q2) no diag_record guard needed, see above. The unrelated modules/apps/home/.config/dolphinrc change stays unstaged; the commit stages only the task files.
  Committed as ab911c2 (6 files); modules/apps/home/.config/dolphinrc stays the user's unstaged change, untouched. Post-commit re-verification: pre-commit hook ok; trailing-newline fix in the two new files re-ran tests/diag-output.sh green (29/29) before the commit.

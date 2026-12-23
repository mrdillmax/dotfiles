# Optimization: remove the proven-dead lib/ state-override branches

From the 060-audit finding appended to done/058's notes, filed per the
user's request 2026-12-12. install.sh:28-46 initialises DO_SYSTEM, FORCE
and ten *_ARG globals; the 056 audit kept them as "alive as menu/lib
state" because it counted READS, not SETTERS. The assignment-site scan
shows no production entry point (CLI, menu, control-center, module bins,
binds) ever sets them to a non-default value. Per the user's rule, each
variable must be shown unused by all three domains — production paths,
tests, agent instructions — and only the proven-dead ones are removed.

Evidence baseline at filing (2026-12-12; RE-VERIFY at pickup — line
numbers drift):

| Variable | Set by | Read by | Verdict at filing |
|---|---|---|---|
| DO_SYSTEM | nothing in production; tests/uninstall.sh env (DO_SYSTEM=1 at :152,:161) | lib/restore.sh:193, lib/uninstall.sh:122 | KEEP — test-pinned; 106 may wire it |
| FORCE | nothing in production; tests env (FORCE=1 at :123); scripts/install-hooks.sh:17,37 FORCE is a SEPARATE script-local variable — do not touch | lib/uninstall.sh:158,163 | KEEP — test-pinned |
| WALLPAPER_ARG | install.sh init only | lib/theme.sh:27-28 | remove override |
| IFACE_ARG | install.sh init only | lib/system.sh:144-159 | KEEP — agent seam (see below) |
| AUTOLOGIN_USER_ARG | install.sh init only | lib/system.sh:176,192 | KEEP — agent seam (see below) |
| CURSOR_ARCHIVE_ARG / CURSOR_THEME_ARG / CURSOR_SIZE_ARG | install.sh init only | lib/cursor.sh:303-311 | remove overrides |
| CATEGORY_ARG / APPS_ARG / PACKAGES_ARG | install.sh init + diagnose-picker.sh:28-32 init (always empty; the script never passes values) | lib/packages.sh:186-239 | remove overrides + diagnose-picker inits |
| KERNEL_LEVEL_ARG | install.sh init only | lib/kernel.sh:121,285 | remove override |

Agent instructions: no AGENTS.md file or docs/ names any of these
variables, EXCEPT the connection below. done/112 (commit 876812b,
user-verified) recorded an explicit KEEP judgement: IFACE_ARG and
AUTOLOGIN_USER_ARG (with MODULES_ARG, which is alive anyway) are "the
real seams for agents running lib functions directly (the AGENTS.md /etc
rule) and for tests" — the reworded warnings at lib/system.sh:158,191
name them, and the AGENTS.md hard rule 1 (direct lib-function /etc
application) is exactly the workflow that uses them. Removing those two
would undo 112's verified work; they stay unless the user overrides.
The other eight have no recorded keep-decision, no test and no
production setter. Hint strings owned by 112 live in the same files —
they stay 112's, but the files overlap.

- [x] Re-run the assignment-site and read-site scans at pickup
      (`grep -rnE '(NAME)=' ... | grep -v '==\|!=\|:-'` plus reads); for
      each variable record all three domains: production paths, tests/,
      agent instructions — done 2026-12-16; the filing table plus the
      pickup deltas in notes are the per-variable record (KERNEL_LEVEL_ARG
      moved to test-pinned KEEP)
- [x] Remove only the proven-dead overrides: collapse each read branch
      to its default path (e.g. `theme="${CURSOR_THEME_ARG:-$CURSOR_THEME}"`
      becomes `theme="$CURSOR_THEME"`); remove the now-unused install.sh
      init lines and diagnose-picker.sh:28-32; update the install.sh:28
      comment block; grep each removed name so no reference survives
- [x] KEEP DO_SYSTEM/FORCE while tests/uninstall.sh pins them; record
      the keep decision in notes (106-system-auto-apply may wire
      DO_SYSTEM for unattended /etc apply — if that landed, skip
      DO_SYSTEM here and say so) — 106 (054ad50) left DO_SYSTEM unwired
      on purpose; KEEP stands, recorded in notes
- [x] KEEP IFACE_ARG/AUTOLOGIN_USER_ARG per done/112's recorded
      judgement (agent seams for the AGENTS.md /etc rule); do not
      reword or remove the warnings at lib/system.sh:158,191 that name
      them — if the pickup scan contradicts this, stop and note it
      instead of overriding a user-verified decision — no contradiction;
      warnings untouched (lib/system.sh:163,196)
- [x] Suite green before and after (058 rule): the removed branches have
      no test coverage, so nothing should be deleted from tests/; if the
      pickup scan finds a test that only exercises a removed branch,
      stop and note it instead of deleting the test — 1127 passed / 0
      failed both before and after; tests/kernel.sh pins
      KERNEL_LEVEL_ARG, so its branches stayed (notes item 1)
- [x] Notes to affected tasks were added at filing (106, 118, 107, 075;
      112 is done/ so its keep-decision is folded into this file
      instead); if the pickup file list differs, update the notes — all
      four exist and reference 131; list matches filing
- [x] make lint; ./tests/run.sh; code-review; commit; move to unverified

Notes: split from 058 (done/) 2026-12-12 per the user's request; finding
origin: 060 audit appended to 058's notes. Supersedes
personal/dead-feature-audit.md §1 "Action: none" for the eight removable
*_ARG (056 counted reads, not setters — the assignment-site scan is the
deciding evidence). Keep-decisions follow done/112 (876812b):
IFACE_ARG/AUTOLOGIN_USER_ARG are agent seams for the AGENTS.md /etc
rule. Run after 118 (same lib/packages.sh hunks; 118 is smaller);
coordinate with 106 if DO_SYSTEM gets wired first. Adjacent dead-code
finding NOT in scope (recorded in 112's done notes for 058/118): the
vestigial unreachable submenus (settings/theme/idle/lid/gamemode/binds/
profiles in menu_items_for) since 24c4324 — needs its own task with
tests/menu.sh in view.

---
date: 2026-12-18
commit: `27cb24d`
files: `install.sh lib/theme.sh lib/cursor.sh lib/packages.sh scripts/diagnose-picker.sh`
check: 1. ./install.sh --dry-run completes with rc=0 and prints the [dry-run] actions, no errors (seen working in the sandbox: 125 dry-run actions, clean 'Done.').
  2. The interactive menu opens and behaves as before: the seven removed overrides had no menu, CLI or module-bin setter, so no menu behaviour changes; the kept seams (IFACE_ARG, AUTOLOGIN_USER_ARG, KERNEL_LEVEL_ARG, DO_SYSTEM, FORCE) are untouched code paths.
done: Removed the proven-dead lib state-override branches (WALLPAPER_ARG; CURSOR_ARCHIVE_ARG/THEME_ARG/SIZE_ARG; CATEGORY_ARG/APPS_ARG/PACKAGES_ARG) from install.sh, lib/theme.sh, lib/cursor.sh, lib/packages.sh and scripts/diagnose-picker.sh, plus the catalog_default_packages_for_category helper the change orphaned. Kept with reasons recorded in the install.sh comment block: DO_SYSTEM/FORCE (tests/uninstall.sh pins them; 106 left DO_SYSTEM unwired on purpose), IFACE_ARG/AUTOLOGIN_USER_ARG (done/112 agent seams), KERNEL_LEVEL_ARG (pickup scan found tests/kernel.sh pins it; the filing verdict 'remove' withdrawn per the 058 stop-rule). make lint ok; suite 74 files / 1127 passed / 0 failed before and after; manual dry-run smoke rc=0 (125 actions); code-review (spec+standards, parallel) clean, two comment fixes applied. Follow-up from the 131 retro (separate commit 33f6661): tests/install-dry-run.sh now automates the manual dry-run smoke. User live-verified 2026-12-18 (check items: headless dry-run rc=0, interactive menu unchanged).
notes: 2026-12-16 pickup scan (RE-VERIFY per filing rule): (1) KERNEL_LEVEL_ARG contradicts the table: tests/kernel.sh run_auto (:102-110) sets it and the v1/v4/v9 cases exercise the override reads at lib/kernel.sh:125,289,329-330. Per the 058 rule ('if the pickup scan finds a test that only exercises a removed branch, stop and note it instead of deleting the test') the read branches and the install.sh init STAY — same test-pinned category as DO_SYSTEM/FORCE; the table's 'remove override' verdict is withdrawn. (2) docs/system.md:37 documents the AUTOLOGIN_USER_ARG override (added by 054ad50/106 after filing) — the 'no docs/ names these variables' claim is stale; it reinforces KEEP, no contradiction with done/112 (warnings at lib/system.sh:163,196 still name both seams). (3) 106 (unverified, 054ad50) explicitly keeps DO_SYSTEM unwired ('system apply is unconditional now'; 'restore/uninstall gates stay test-pinned per 131') — DO_SYSTEM/FORCE KEEP stands. (4) catalog_default_packages_for_category (lib/packages.sh:84) is called only from the CATEGORY_ARG branch being removed — orphaned by this change, removed per the 'remove only what your change made unused' rule. (5) Pre-existing dead code left untouched: scripts/diagnose-picker.sh:24 ALL=0 — nothing reads ALL; its SC2034 comment claims reads that do not exist. (6) Baseline green: ./tests/run.sh 74 files, 1127 passed, 0 failed. (7) Affected-task notes (106 unverified, 118 unverified, 107 blocked, 075 done) all present and reference 131 — pickup list matches filing, no update needed. (8) Pre-existing uncommitted change modules/apps/home/.config/dolphinrc — not from this task, excluded from the commit.
  2026-12-16 code-review (two parallel read-only agents): Spec axis — no findings; the orphan-helper deletion (catalog_default_packages_for_category) judged in scope per the 'remove only what your change made unused' rule; KEEP decisions (DO_SYSTEM, FORCE, IFACE_ARG, AUTOLOGIN_USER_ARG, KERNEL_LEVEL_ARG) confirmed honoured and the collapsed branches confirmed behaviour-preserving for the always-empty case; the per-variable three-domain record = filing table + pickup deltas in notes. Standards axis — no hard violations; every factual claim in the new comments verified true against tests/uninstall.sh, tests/kernel.sh and lib/system.sh; two judgement fixes applied to the install.sh comment: (a) 'the menu leaves them empty and picks interactively' was inaccurate for the remaining three (none is menu-picked; KERNEL_LEVEL_ARG falls back to CPU auto-detection, lib/kernel.sh:288-289) — reworded; (b) the 'AGENTS.md hard rule 1' citation replaced with an inline statement because AGENTS.md is git-ignored local tooling and would rot in a shipped comment. Final checks: make lint ok; ./tests/run.sh 74 files, 1127 passed, 0 failed; install.sh --dry-run smoke rc=0 (125 dry-run actions, clean Done).

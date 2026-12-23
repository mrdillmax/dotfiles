# audit: exclude local agent tooling docs from the monitor-name portability check

scripts/audit.sh's "Monitor portability" check greps the working tree for
HDMI-A-*/DP-*/eDP-*/HEADLESS-* and FAILs on any hit. Its pass message says
"no hardcoded monitor names outside the host preset and docs", but the grep
excludes only README.md, README.uk.md and monitors.conf.sh — so the
git-ignored docs/agents/tool-docs/ (local agent tooling, never shipped)
triggers the FAIL. Seen 2026-12-16: `make audit` in ai-box reports
"15 passed, 3 warnings, 1 failures", the single FAIL being
docs/agents/tool-docs/hyprland.md window-rule doc lines. The shipped
docs/*.md are clean; only the agent tooling docs match.

- [x] Decide the exclusion: all of docs/ or only docs/agents/. The check
      guards shipped-config portability, so shipped docs arguably should
      not FAIL either (READMEs already do not); confirm with the user if
      the intent is ambiguous.
- [x] Align the grep exclusions with the pass message so `make audit` is
      green on a clean tree; keep the check genuine — it must still scan
      every shipped file (tests/AGENTS.md: never weaken a check).
- [x] Pin the behavior with a test (tests/ conventions: temp tree, stubs,
      mutation check recorded in notes).

---
date: 2026-12-18
commit: `6df0c0c`
files: `scripts/audit.sh tests/audit-monitors.sh`
check: 1. Run make audit on the host: "Monitor portability" passes (it used to FAIL on docs/agents/tool-docs/hyprland.md). 2. Optional: put DP-1 into a shipped file such as lib/common.sh, re-run make audit, confirm the check FAILs naming that line, then revert.
done: User verified: make audit green on the host; Monitor portability no longer fails on the git-ignored docs/agents/tool-docs.
notes: Decision: excluded all of docs/ (--exclude-dir=docs), not just docs/agents/: the pass message already claims docs are out of scope and READMEs were excluded by name; docs/ never ships (nothing in install.sh/lib links it into $HOME); the only dir named docs in the tree is the top-level one (find). Kept the check genuine: modules/hosts/lib/scripts still scanned, pinned by tests/audit-monitors.sh.
  Mutation check (2026-12-16): removed --exclude-dir=docs from scripts/audit.sh -> tests/audit-monitors.sh red (3 FAIL: clean-tree check fails, tool-docs and docs/system.md leak into the fail list); restored byte-identical (diff + trailing newline verified) -> green. Pre-existing uncommitted change modules/apps/home/.config/dolphinrc left untouched and out of the commit.
  Code review (both axes) fixed before commit: (1) initial --exclude-dir=docs was basename-wide and would skip a shipped modules/<name>/home/.../docs/ subtree (home/ trees are stowed wholesale) — replaced with a full-path post-filter grep -v "^$DOTFILES_DIR/docs/"; (2) the comment claim "the pass message names exactly those" was false (the message omits comment lines) — softened; (3) test extended with nested-docs and lib fixtures so an exclusion of lib/scripts/packages or a basename-wide docs filter goes red. Mutation checks round 2: removed the post-filter -> 3 FAIL; replaced it with basename-wide grep -v "/docs/" -> red on app/docs/panel.conf; restored byte-identical (diff + trailing newline) -> green. The "confirm with the user if ambiguous" step was resolved without user confirmation because Autonomous mode treats the task as approved design and the evidence was unambiguous (pass message + README precedent + docs/ never ships). Pre-existing uncommitted modules/apps/home/.config/dolphinrc change left untouched.
  Renumbered 2026-12-17 from 133 to 163 (task 159): the duplicate id 133 with 133-mouse-tune-device-overrides-across-sessions made scripts/check-task-files.sh fail and with it make check audit. Picked this file because its log is cited by fewer historical session logs (least churn); the mouse-tune file keeps id 133. Log renamed to personal/logs/163-audit-monitor-name-docs-exclusion.log. Historical prose in the 129/132 notes keeps the old names: they are transcripts of the collision as observed.

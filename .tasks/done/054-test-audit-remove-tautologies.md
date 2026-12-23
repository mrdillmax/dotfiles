# Test suite audit: remove or rewrite tautologies

Second slice of the test suite audit. Depends on the inventory in
`personal/test-audit.md` (053).

- [x] Read `personal/test-audit.md` (the inventory from 053)
- [x] Remove or rewrite the tautological tests listed there
- [x] Replace each removed tautology only where a real behavior check can
      take its place; note the gap in `personal/test-audit.md` for 055
- [x] Update `personal/test-audit.md` with what changed and any new
      findings; make lint + ./tests/run.sh

Notes: part of the old test-suite-audit task (split 2026-12-07). Depends on
       053; findings and the running state live in `personal/test-audit.md`,
       not in task-file Notes. Order: 053 -> 054 -> 055, after the bug
       audit (049-052).

---
date: 2026-12-12
commit: `55440d7`
files: `tests/greeter.sh tests/layout.sh tests/theme-templates.sh tests/configs.sh tests/optional-modules.sh tests/lua-binds.sh tests/idle.sh`
check: Run make lint and ./tests/run.sh on the host — both must be green (test-only change; nothing rendered by install.sh is affected).
done: Tautologies removed or rewritten per the 053 audit; runtime replacements added to lua-binds.sh; gaps 8-11 recorded in personal/test-audit.md for 055.
notes: failed rc=124, see personal/logs/054-test-audit-remove-tautologies.log
  Handoff 2026-12-11: working tree already contains uncommitted partial 054 work - tests/greeter.sh and tests/layout.sh with two tautological checks removed (autostart-waits greeter check; layout powermenu/dunst/uwsm path greps). Suite ran green on them (3 files, 19 passed per personal/logs/054 log). A new session should verify these diffs, adopt them (or redo), then handle the rest of the tautology list in personal/test-audit.md (theme-templates 2-3, configs 2/6/9/10, optional-modules 5-6). Depends on 053 finishing the audit file first.
  Plan (session 2026-12-12): adopt working-tree diffs (greeter (4), layout (3)-(5) - old paths dead after 049-052 audit). theme-templates: drop registration greps (covered by configs.sh 7/8) + Inter grep. configs: drop (2)(6)(9)(10); (9) cancel_ratio moves into lua-binds as a real check. optional-modules: drop (6) bind greps, keep (5) unit pins; osd Mute/BrightnessUp + emoji rofimoji CMD move into lua-binds (harness dsp.exec_cmd records cmds now). idle: SERVICES pin -> source module.conf (mirrors install.sh load_module_conf); template greps -> keep only negative DPMS guard; drop dpms(on) negative grep (behavior check covers it). NEW FINDING: hypridle.conf.in and idle-tune render_config are independent artifacts (render hardcodes printf, never reads the template), so audit's 'template greps redundant with rendered checks' is only partially true - dropped positive template pins noted as a 055 gap. mouse-sensitivity.sh does NOT assert gesture output (--show prints no gestures), so configs (10) removal leaves the tuner gesture section unpinned - 055 gap.

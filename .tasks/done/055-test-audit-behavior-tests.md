# Test suite audit: add behavior tests

Final slice of the test suite audit. Catches the failures the user actually
sees live; depends on 053-054.

- [ ] Read `personal/test-audit.md` (inventory and gaps from 053-054)
- [ ] Add behavior tests where real breakage goes unnoticed: scripts run and
      exit 0 / produce expected output, configs load without errors Hyprland
      would show on screen
- [ ] Mutation-check every new test: break the target once, confirm the test
      fails, restore it
- [ ] Update `personal/test-audit.md`; make lint + ./tests/run.sh;
      code-review; commit; move to unverified

Notes: part of the old test-suite-audit task (split 2026-12-07). Depends on
       053-054; findings and state live in `personal/test-audit.md`. Order:
       053 -> 054 -> 055, after the bug audit (049-052).
       Concrete gap example (retro 2026-12-06): the control center
       Configuration page stopped opening live (user report, Dec 2026)
       while tests/control-center.sh stayed green — the tests source the
       script and stub pick_icon/message/dependency checks, so nothing
       exercises the real rofi build path. A behavior test that runs each
       page function once (stub rofi recording args, or failing on
       unexpected ones) would have caught it.

---
date: 2026-12-12
commit: `e0c19a7`
files: `tests/control-center-rofi.sh tests/fish-autologin.sh tests/gamemode.sh tests/greeter.sh`
check: Run ./tests/run.sh (52 files, 735 passed) and make lint; no live-session step needed — all four new tests are stub-based. Gaps 1, 2, 6, 8 of the 055 list are closed; see personal/test-audit.md 055 results for what stays open.
done: Verified live: ./tests/run.sh green (52 files, 735 passed), make lint ok; all four new tests are stub-based, no live-session step required.
notes: Legacy coverage gaps (task 018 review, 2026-12-10): the retired grep-only suite (personal/legacy/legacy/, 30 tests removed from tests/ in 710ebe8, 2026-11-20) covered areas the current suite does not. The old tests are stale (November state; targets rewritten since) — reference only, never revive verbatim. Uncovered areas: scripts/sync.sh; scripts/pkg-sync.sh (local.tsv drift); scripts/doctor.sh (only v2 managed.tsv fields tested); bootstrap.sh; hooks/pre-commit; install.sh --help flag coverage; lib/kernel.sh AUR gpg keyserver; repositories/multilib + --repositories action; modules/ram-cache; modules/autostart; lid-handler.sh behavior; lib/dock.sh; cursor theme asset (wallpaper first-run is covered by tests/wallpaper.sh); spicetify installer; fish first-run session and autologin template rendering. Covered by the current suite (no gap): control-center, dns, gamemode, idle, menu, restore, services, system-files, catalog/app-picker, binds-cheatsheet, hypr defaults, monitor-profiles, theme-menu, theming.
  failed rc=124, see personal/logs/055-test-audit-behavior-tests.log
  055 session scope (prior attempt timed out, rc=124): cover the four highest-value feasible gaps — (6) control-center real rofi build path (new tests/control-center-rofi.sh, rofi binary stubbed so rofi_pick/rofi_index/pick_icon/message/ask_confirm run for real), (1) gamemode runtime (extend tests/gamemode.sh with a hyprctl-stub behavior section), (2) autostart greeter gate (extend tests/greeter.sh: marker blocks entries, removal unblocks), (8) fish autologin uwsm gate (new tests/fish-autologin.sh with uwsm/tty stubs). Remaining gaps (3,4,5,7,9,10,11 + legacy list) stay open and are documented in personal/test-audit.md. Prior session timeout: keep each test small, no full-suite runs until edits are done.
  Done 2026-12-12: gaps 6/1/2/8 closed (see personal/test-audit.md '055 results'). Review fixes applied: control-center-rofi test copies the rasi instead of pointing XDG_CONFIG_HOME at the repo; fish test guards missing fish and asserts the tty is not consulted on may-start failure; gamemode capture-once stub is counter-aware (mutation-verified); duplicated env prefixes removed.

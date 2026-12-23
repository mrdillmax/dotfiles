# Audit tests asserting command absence under inherited PATH

A test that asserts a command is missing (expected failure, a
"not found"/"missing" message, `env -u`, a `command -v` guard) while
inheriting the host `$PATH` can be masked: `~/.local/bin` is on the
default PATH and provides this repo's own module scripts. Commit aa9ff33
fixed exactly this leak in tests/binds-broken.sh (found by the code
review, not the implementation); tests/AGENTS.md now documents the rule
(git-ignored, on-disk only).

Audit every tests/*.sh file for absence assertions and check whether the
run inherits the host `$PATH`. For each at-risk test, switch it to an
explicit PATH the way tests/firewall.sh (PATH="$work/bin" plus
EXTERNAL_PATH="/usr/bin:/bin") and tests/hypr-float.sh (env -i with a
minimal bin dir) do. The stub-for-presence pattern
`PATH="$work/bin:$PATH"` is correct and stays untouched.

Each fixed test needs a mutation check per tests/AGENTS.md: put the
"missing" command back on the test's PATH and confirm the test goes red.

---
date: 2026-12-16
commit: `none`
files: `none`
check: No live check needed — audit-only task, no repo files changed (commit: none); tests/*.sh untouched (git diff empty; the only dirty file is the user's pre-existing modules/apps/home/.config/dolphinrc WIP, left unstaged). Review the zero-findings verdict and the per-test classification in this file's notes.
notes: Retro follow-up of 069. The Standards review axis caught the
  binds-broken.sh leak; the implementation agent missed it until review.
  Scope: tests/*.sh only; no production code.
  2026-12-16: AUDIT DONE — zero at-risk absence assertions; no test changed, so no mutation check was needed. Method: swept all 75 tests/*.sh for absence-assertion wording (not found / missing / not installed / command -v / env -u / without / refuse* / abort / skip / fallback / absent / dead) and read every candidate against its script under test. Every absence assertion is already isolated from the host $PATH, in four groups:
    (a) explicit minimal PATH or env -i + minimal bin dir: firewall.sh, binds-broken.sh (aa9ff33; the commit message confirms 'explicit PATH without the host's ~/.local/bin'), nightlight.sh (iso-bin/fail-bin), panel-brightness.sh (isobin/emptybin), brightness.sh (empty), idle.sh (empty-bin), gamemode.sh (bin-only-bash), hypr-float.sh (minbin), hypr-float-taskbar.sh (norofi/nostub), hypr-float-titlebar.sh (nostub), stow-link.sh (nostow), control-center.sh (float-empty-bin), hyprtools.sh (one-dir fallback/qt PATH), services.sh (work/bin only).
    (b) function-level overrides instead of PATH lookups: control-center.sh (have(), nightlight.sh()), hyprtools.sh (have()).
    (c) deterministic failure stubs prepended to PATH (exit 1/7/9/22), so the outcome never depends on the host PATH: hypr-version.sh (stub exit 1 -> require_hypr_version dies on the empty version, lib/common.sh:237-239), kernel.sh (NO_FALLBACK), audit-monitors.sh, audit-units.sh, packages.sh, dns.sh, system-files.sh, diag-output.sh, record.sh, greeter.sh, install-spicetify.sh, unit-cleanup.sh, update-check.sh.
    (d) env/file seams with no command lookup: battery.sh (BAT_DIR), modules-select.sh (sysfs glob; the assertion branches on the same glob), monitor-profiles.sh (MONITORS_JSON), module-package-gate.sh (BACKLIGHT_SYSFS), lua-binds.sh + ws-binds.sh (XDG_STATE_HOME pinned, package.path=''), env -u session/display vars (hypr-float.sh:225, gamemode.sh:222, binds.sh:320 — the guards test env vars; require_session checks hyprctl first, so a hyprctl-less host fails red, never masks). File/state-based absence (not commands): unit-cleanup, lid-handler, record, theme, migrations, monitors, menu, check-task-files, task-move, wallpaper, third-party, catalog, theme-templates, configs, pavucontrol, waybar-monitor, optional-modules. Sanctioned skip guards (command -v -> record pass + skip, tests/AGENTS.md convention): configs, lua-binds, ws-binds, hypr-zoom, greeter, fish-autologin, mouse-sensitivity, binds, hypr-float*, optional-modules, diag-output, pre-commit, lint-scope, qt-theme, split-monitor, gestures, hypr-headless, gamescope-render. binds.sh --broken uses the fictitious no-such-cmd-xyz — unresolvable on any PATH.
    Baseline: make lint ok; ./tests/run.sh 75 files, 1142 passed, 0 failed. Empty repo diff (verdict lives in this git-ignored task file only): code-review agents skipped per the empty-diff rule; the verdict was verified directly against the test sources and lib/common.sh (require_session, require_hypr_version). Sandbox note: AI_BOX=1 and the live ~/.local/bin is absent here, so the masking premise is not reproducible in-sandbox; the audit is static and the premise is repo-documented (tests/binds-broken.sh:69-73, tests/AGENTS.md gotchas, aa9ff33). User WIP modules/apps/home/.config/dolphinrc left untouched and unstaged.

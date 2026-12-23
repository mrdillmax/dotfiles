# Retro round 2: commit pending fixes and tests

---
date: 2026-12-07
commit: `7169443 + 9bc529d`
files: `lib/common.sh install.sh lib/migrate.sh tests/hypr-version.sh tests/migrations.sh tests/optional-modules.sh THIRD_PARTY.md modules/split-monitor-workspaces/plugin/LICENSE modules/split-monitor-workspaces/plugin/README.md`
check: after ./install.sh:
    1. the migration step no longer prints the false sort error
    2. the Hyprland version gate still refuses versions below 0.55
    3. the split-monitor-workspaces plugin still loads (the LICENSE change is cosmetic)
done: Verified live: migration step prints no false sort error; version gate accepts 0.57.2 without false refusal; plugin variant loads (symlink present, configerrors empty — Lua plugin required via config, hyprctl plugin list does not show Lua plugins by design).
notes: The broader static-grep test issue is out of scope here; it belongs to the user's test-audit tasks (053-055, state in personal/test-audit.md). personal/smw-upstream is a full upstream clone kept for verification (git-ignored); the user may delete it.
    Re-run 2026-12-07: lint ok; tests 581 passed / 2 failed — both pre-existing in HEAD (tests/style.sh: AGENTS.md and docs/agents/issue-tracker.md lack a final newline, from the user's doc commit 784c31b; files untouched here, out of scope). modules/AGENTS.md vendoring text was already committed in 784c31b, so commit 2 covers only THIRD_PARTY.md, LICENSE, README.md.

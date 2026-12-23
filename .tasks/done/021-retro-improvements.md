# Retro improvements: findings capture, /tmp ban, retro fixes

---
date: 2026-12-07
commit: `4ae76f6`
files: `AGENTS.md docs/task-files.md docs/agents/issue-tracker.md tests/run.sh tests/style.sh tests/lua-binds.sh tests/ws-binds.sh assets/cursors/win11-concept-cursors/index.theme modules/apps/home/.config/micro/bindings.json modules/apps/home/.config/vesktop/settings/settings.json`
check: nothing live to install (docs + tests only). Outside the sandbox
  run `make lint` and `./tests/run.sh` (expect all green, 38 files),
  and confirm the new AGENTS.md rules (Sandbox, Persistence rule,
  skills under personal/skills/) read as intended.
done: Verified: make lint ok, ./tests/run.sh all green (42 files, 591 passed, 0 failed); AGENTS.md Sandbox and Persistence rules read as intended; personal/skills/ absence confirmed intentional (user rejected).
notes: retro item 4 (free read of live ~/.config) rejected by user.
  Trailing-whitespace files (spicetify, matugen, pihole example)
  left as pre-existing, out of scope. audit's 2 systemd failures
  seen in the sandbox are environment noise (empty $HOME), not
  repo regressions.

# Retro #2b: task-move script, global whitespace check, AGENTS.md fixes

---
date: 2026-12-07
commit: `7c066f1, 335a71b`
files: `AGENTS.md scripts/task-move.sh tests/task-move.sh tests/style.sh modules/apps/home/.config/spicetify/config-xpui.ini.in modules/matugen/home/.config/matugen/templates/dunstrc modules/matugen/home/.config/matugen/templates/system24.css`
check: nothing to install (repo tooling only). On the live machine run ./tests/run.sh task-move and ./tests/run.sh style (expect green); scripts/task-move.sh --help prints usage. The style.sh global whitespace check passes on the live tree too.
done: Verified: user's live make check run had tests/task-move.sh and tests/style.sh green (global whitespace check passes on live tree); scripts/task-move.sh --help prints usage.
notes: Subtask 1 (task-move.sh) committed as 335a71b after interview; subtasks 2+3 as 7c066f1. task-move.sh refuses without changes on ambiguous input (no/multiple [~] blocks, title mismatch, duplicate title).

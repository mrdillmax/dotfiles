# Fix tests: they touch the live system instead of using stubs

---
date: 2026-11-28
commit: `cd7782b` + `55e543b`
files: `tests/idle.sh`, `tests/control-center.sh`
done: added pgrep/pkill stubs in idle test; added notify/pick_icon/rofi_pick stubs in all control-center page subshells | live check needed: no

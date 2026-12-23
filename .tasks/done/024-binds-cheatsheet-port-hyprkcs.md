# binds-cheatsheet: port hyprKCS core features (no GUI)

---
date: 2026-12-07
commit: `5068b42`
files: `modules/binds-cheatsheet/home/.local/bin/binds-cheatsheet.sh tests/binds.sh`
check: after ./install.sh: run 'binds-cheatsheet --broken' (expect no output errors on your config), 'binds-cheatsheet --free-keys' shows a plausible free list, and 'binds-cheatsheet --delete "SUPER + <some bind you added>"' removes a test bind from the symlinked config without breaking it (verify with ls -l that hyprland.lua is still a symlink)
done: Verified live: --free-keys plausible, --delete removes a test bind and keeps hyprland.lua a symlink with config intact. --broken works but flags two dead lid-switch binds on desktop (lid-handler.sh absent) — separate config issue, split into task 069.
notes: also includes lint/style fixes for task-move.sh from 12dec10

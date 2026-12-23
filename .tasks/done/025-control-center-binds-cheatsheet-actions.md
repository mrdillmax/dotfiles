# control-center: expose binds-cheatsheet management actions

---
date: 2026-12-10
commit: `0fd45dd`
files: `modules/binds-cheatsheet/home/.local/bin/binds-cheatsheet.sh modules/control-center/home/.local/bin/dotfiles-control-center tests/binds.sh tests/control-center.sh`
check: after ./install.sh: open the control center -> Configuration -> Keybinds; each of the five rows must work: View opens the rofi table, Edit opens the editor, Check broken shows the result, Delete picks a bind and Yes removes it (then ls -l ~/.config/hypr/hyprland.lua is still a symlink), Free keys lists combos
done: User verified live 2026-12-10: all five Keybinds rows work. Separate pre-existing rofi dim-text display bug reported in the same check — tracked as todo 103.
notes: reload after delete mirrors edit_bind_page; edit still exits the control center (pre-existing)
